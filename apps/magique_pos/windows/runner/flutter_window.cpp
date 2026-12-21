#include "flutter_window.h"

#include <optional>
#include <flutter/standard_method_codec.h>
#include <inputpaneinterop.h>
#include <windows.ui.viewmanagement.h>
#include <wrl.h>
#include <wrl/wrappers/corewrappers.h>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  keyboard_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "magique/pos_window",
      &flutter::StandardMethodCodec::GetInstance());
  keyboard_channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "minimizeWindow") {
      ::ShowWindow(GetHandle(), SW_MINIMIZE);
      result->Success();
      return;
    }
    if (call.method_name() != "setInAppKeyboardActive") { result->NotImplemented(); return; }
    const auto* active = call.arguments() ? std::get_if<bool>(call.arguments()) : nullptr;
    if (active && *active) {
      SetTimer(GetHandle(), 7181, 200, nullptr);
      HideSystemKeyboard();
    } else { KillTimer(GetHandle(), 7181); }
    result->Success();
  });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  KillTimer(GetHandle(), 7181);
  keyboard_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::HideSystemKeyboard() {
  if (GetAncestor(GetForegroundWindow(), GA_ROOT) != GetHandle()) return;
  Microsoft::WRL::ComPtr<IInputPaneInterop> interop;
  Microsoft::WRL::Wrappers::HStringReference name(RuntimeClass_Windows_UI_ViewManagement_InputPane);
  if (FAILED(RoGetActivationFactory(name.Get(), IID_PPV_ARGS(&interop)))) return;
  Microsoft::WRL::ComPtr<ABI::Windows::UI::ViewManagement::IInputPane2> pane;
  if (FAILED(interop->GetForWindow(GetHandle(), IID_PPV_ARGS(&pane)))) return;
  boolean hidden = false;
  pane->TryHide(&hidden);
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_TIMER && wparam == 7181) { HideSystemKeyboard(); return 0; }
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
