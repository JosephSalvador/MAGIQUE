// Stub implementation for Native / VM / Unit Test environments

void platformOpenPrintWindow(String htmlContent) {
  // No-op in headless test or native desktop (handled by OS print plugins if needed)
}

void platformDownloadRawFile(String content, String fileName) {
  // No-op in headless test
}
