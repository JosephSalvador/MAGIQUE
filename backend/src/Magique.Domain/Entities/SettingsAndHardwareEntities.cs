using Magique.Domain.Enums;

namespace Magique.Domain.Entities;

/// <summary>
/// Persisted enterprise configuration entry (org.system_settings).
/// BusinessUnitId == null means Group-wide default; non-null means subsidiary override.
/// </summary>
public class SystemSetting
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid? BusinessUnitId { get; set; }
    public string Category { get; set; } = "Organization"; // Organization, Security, Operations, Finance, Notifications
    public string Key { get; set; } = string.Empty;
    public string Value { get; set; } = string.Empty;
    public string DataType { get; set; } = "String"; // String, Bool, Int, Decimal, Json
    public bool IsSensitive { get; set; } = false;
    public Guid? UpdatedByUserId { get; set; }
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}

/// <summary>
/// Centralized enterprise peripheral & POS hardware registry (org.hardware_devices).
/// Enables branch-level management of receipt printers, thermal label printers, scanners, and cash drawers.
/// </summary>
public class HardwareDevice
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid BusinessUnitId { get; set; }
    public Guid? LocationId { get; set; }

    public string DeviceCode { get; set; } = string.Empty; // e.g. DEV-1001
    public string Name { get; set; } = string.Empty;       // e.g. Oysterbay Front Bar KD582
    public HardwareDeviceType DeviceType { get; set; } = HardwareDeviceType.ReceiptPrinter;
    public HardwareConnectionType ConnectionType { get; set; } = HardwareConnectionType.WindowsSpooler;
    public string ConnectionTarget { get; set; } = string.Empty; // Printer name, LAN IP, COM port, or USB HID
    public int? Port { get; set; } = 9100;

    public int? PaperWidthMm { get; set; } = 58;  // 58, 80, or 50 for stickers
    public int? LabelHeightMm { get; set; }       // 50 or 30 for thermal labels
    public HardwareProtocol Protocol { get; set; } = HardwareProtocol.EscPos;

    public bool AutoCut { get; set; } = true;
    public bool OpenCashDrawerOnCash { get; set; } = false;
    public bool IsDefaultForLocation { get; set; } = false;
    public bool IsActive { get; set; } = true;
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }

    public DateTime? LastTestedAt { get; set; }
    public string? LastTestStatus { get; set; }
    public string? Notes { get; set; }

    public Guid? CreatedByUserId { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
}
