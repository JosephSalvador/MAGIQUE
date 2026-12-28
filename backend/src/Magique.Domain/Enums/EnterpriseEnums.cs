namespace Magique.Domain.Enums;

public enum LocationType
{
    HeadOffice = 1,
    Branch = 2,
    Warehouse = 3,
    Studio = 4,
    Bar = 5,
    StorageArea = 6,
    Venue = 7
}

public enum VendorCategory
{
    BeverageSupplier = 1,
    EquipmentVendor = 2,
    RepairWorkshop = 3,
    Logistics = 4,
    GeneralServices = 5
}

public enum MaintenanceIncidentStatus
{
    Reported = 1,
    Assessed = 2,
    InWorkshop = 3,
    Repaired = 4,
    WrittenOff = 5
}

public enum BarStockMovementType
{
    InitialStock = 1,
    PurchaseReceive = 2,
    TransferToFrontBar = 3,
    RecipeDepletion = 4,
    DirectSale = 5,
    WastageOrBreakage = 6,
    BlindAuditVariance = 7,
    StockAdjustment = 8,
    InterVenueTransferOut = 9,
    InterVenueTransferIn = 10,
    VoidReversal = 11,
    SalesSwapReversal = 12,
    SalesSwapReplacement = 13,
    MainStoreSpoilage = 14
}

public enum BarOrderStatus
{
    Open = 1,
    Completed = 2,
    Voided = 3
}

public enum BarStationType
{
    LocalBeerAndSoda = 1,
    Spirits = 2,
    Cocktail = 3,
    Kitchen = 4,
    Chipsi = 5,
    Shisha = 6,
    VipBar = 7
}

public enum BarPaymentMode
{
    PayFirst = 1,
    OpenTab = 2,
    DepositFirst = 3,
    AuthorizedCreditOnly = 4
}

public enum BarPaymentStatus
{
    Unpaid = 1,
    PartiallyPaid = 2,
    Paid = 3
}

public enum BarProductTrackingMode
{
    CrateAndUnit = 1,
    BottleAndTot = 2,
    PortionOrService = 3
}

public enum BarTicketStatus
{
    AwaitingPayment = 1,
    Queued = 2,
    Issued = 3,
    Voided = 4
}

public enum BarGrnStatus
{
    Pending = 1,
    Approved = 2,
    Rejected = 3,
    Draft = 4,
    Posted = 5
}

public enum BarRestockStatus
{
    Pending = 1,
    Dispatched = 2,
    Received = 3,
    Rejected = 4
}

public enum BarShiftStatus
{
    Active = 1,
    ClosedClean = 2,
    ClosedWithVariance = 3
}

public enum OpenBottleMeasureMethod
{
    None = 0,
    VisualSlider = 1,
    GramScale = 2
}

public enum BarOrderItemSaleMode
{
    WholeUnit = 1,
    SingleTot = 2,
    DoubleTot = 3,
    CocktailRecipe = 4,
    Portion = 5
}

public enum BarBreakageStatus
{
    Pending = 1,
    Approved = 2,
    Rejected = 3
}

public enum HardwareDeviceType
{
    ReceiptPrinter = 1,
    LabelPrinter = 2,
    BarcodeScanner = 3,
    CashDrawer = 4,
    PosTerminal = 5
}

public enum HardwareConnectionType
{
    WindowsSpooler = 1,
    NetworkTcp = 2,
    SerialCom = 3,
    UsbHid = 4,
    Bluetooth = 5
}

public enum HardwareProtocol
{
    EscPos = 1,
    Tspl = 2,
    Zpl = 3,
    Pdf = 4,
    HidKeyboard = 5
}

public enum VenueZoneMode
{
    TableFree = 1,
    TableTracked = 2
}

public enum VenueTableFloorStatus
{
    Free = 1,
    Occupied = 2,
    NeedsClearing = 3
}

public enum BarDiscountType
{
    FreeDrink = 1,
    PercentOff = 2,
    FixedTzs = 3
}

public enum BarCashCustodyStatus
{
    Unpaid = 0,
    Collected = 1,
    Submitted = 2,
    Confirmed = 3,
    PartiallyConfirmed = 4,
    Disputed = 5,
    Settled = 6,
    Reversed = 7
}

public enum BarShiftScheduleType
{
    Morning = 1,
    Afternoon = 2,
    Evening = 3,
    Night = 4,
    Overnight = 5,
    Weekend = 6,
    SpecialEvent = 7,
    Emergency = 8
}

public enum BarPolicyScope
{
    CounterTemporary = 1,
    CounterPermanent = 2,
    VenueZone = 3,
    VenueDefault = 4,
    GroupMandatory = 5
}

public enum BarAlertSeverity
{
    Info = 1,
    Warning = 2,
    Critical = 3
}

public enum BarInvestigationStatus
{
    Open = 1,
    UnderReview = 2,
    Resolved = 3,
    Dismissed = 4
}
