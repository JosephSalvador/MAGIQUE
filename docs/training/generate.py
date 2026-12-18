from pathlib import Path
import textwrap
out=Path('docs/training')
out.mkdir(exist_ok=True)
pages=[
("Training guide","Magique Business OS | Bar operations",[
("Start here","This guide covers the portal, POS, Operations and Client apps. Use your own account and select the correct business unit. Menus depend on permissions and device size."),
("How to read","Blue labels represent controls or navigation paths. The interface reference at the end contains images rendered from the actual Flutter widgets using training data."),
("Training practice","Use a training business unit. Avoid posting real sales, stock receipts or account changes during practice.")]),
("Who does what","Choose the role during staff registration",[
("Bartender","Prepare bar tickets and update their progress. Check the queue for the correct station."),
("Waiter","Use Order to select a table or service location, add items and send the order."),
("Cashier","Review open bills and collect payments using the available payment controls."),
("Cooker / Jikoni","Work on kitchen tickets in the queue."),
("Supervisor / Manager","Supervise shifts and exceptions. Managers can maintain menu and stock where authorized."),
("Storekeeper / Store Lead","Receive or dispatch stock within assigned access. Store Lead can approve relevant transfers."),
("Accountant / Auditor / Staff","Accountant handles billing, auditor reviews reports, and Staff / Requester submits permitted requests. Grant only the access needed.")]),
("Register a staff member","Portal > Users & Access > Add Staff",[
("1  Open","Sign in with staff provisioning permission. Open Users & Access and choose Add Staff."),
("2  Enter details","Enter full name and email. Select at least one Business Unit. Choose the role preset, then check the department."),
("3  Review","Check the selected role, business unit and optional PIN. Use Custom Access only if authorized."),
("4  Submit","Click Create Staff. On success, review Initial Login Credentials. Use Copy All or individual copy controls and share privately with the staff member."),
("5  Verify","Find the person in the staff list. If waiting for approval, use Approve when authorized. Have the person sign in and change initial credentials when prompted.")]),
("Maintain staff access","Portal > Users & Access > staff row",[
("Find the account","Filter by business unit or department. Check Active, Waiting or Locked as appropriate."),
("Open actions","Use View Profile for details. Use Role & Access to review permissions, or Edit to change staff details."),
("Account recovery","Use Reset Password / PIN when authorized. Verify the person's identity before issuing new credentials."),
("Lock or unlock","Use Lock or Unlock on the correct account and confirm the action. Review Audit Log for recorded activity.")]),
("Register a product","Portal > Menu & Stock > Add Item",[
("1  Open","Use a manager or store role with access to Menu & Stock. Choose Add Item to open Add Menu Item."),
("2  Identify","Select the category and enter the product name. Check the station assignment and unit type."),
("3  Price and tracking","Enter cost and selling price. Review volume, crate size, tracking mode and reorder level where shown. Enable tot sales only when applicable."),
("4  Opening stock","Enter Starting Main Store Stock only for actual opening quantities. Check units carefully before submitting."),
("5  Confirm","Submit the final step. Look for Item Added Successfully, then refresh Menu & Stock and verify the item, station and price.")]),
("Receive and dispatch stock","Portal > Receive Stock / Menu & Stock",[
("Receive","Open Receive Stock and select the receive action. Enter supplier and invoice details, select the product and quantity, and attach the slip if requested."),
("Review deliveries","Check Stock Deliveries. An authorized reviewer can select Approve or Reject on a pending delivery after checking the physical quantity."),
("Request restock","In Menu & Stock select the relevant item and Restock. Enter Restock Qty and submit the request."),
("Dispatch","Review the transfer, select Dispatch and enter the Main Store PIN when prompted. Check Units Issued and Empty Bottles Returned where applicable."),
("Verify","Refresh and check Main Store and Counter balances. Investigate differences before repeating a transaction.")]),
("Take an order","POS > Order | Waiter / floor staff",[
("1  Sign in","Open POS and sign in with your assigned credentials. Confirm the venue and duty status."),
("2  Select location","Open Order. Select the correct table, room or service location on the floor view."),
("3  Add products","Choose items from the menu and set quantities. Check the order and any station routing before sending."),
("4  Follow progress","Send the order using the available order action. Check the ticket status. Avoid sending a second time unless the first attempt failed."),
("5  Settle","Direct the guest to the cashier or use the authorized billing workflow. Verify the table and amount.")]),
("Prepare tickets","POS > Queue | Bartender / Cooker",[
("1  Open queue","Sign in with your own role. Bartenders and kitchen staff may land directly on Queue."),
("2  Read ticket","Check the order reference, location, items and quantities. Queue filtering depends on your role and department."),
("3  Prepare","Prepare the items and use the ticket status actions shown to mark progress. Hand items to the correct server."),
("4  Exceptions","Ask a supervisor about wrong items or voids. Authorized managers and supervisors can access void controls where available.")]),
("Collect payment and close duty","POS > Cashier / Shift controls",[
("Collect","Open Cashier and identify the correct bill. Check items, total and payment method. Record the payment using the displayed controls and verify the resulting status."),
("Receipt","Use the available receipt or printer control after confirming payment. Check printer settings if nothing prints."),
("Open or close shift","Authorized supervisors and managers use Open Shift or Close Shift. Enter the requested counts and review the totals before confirming."),
("Switch staff","Use Lock / Switch Staff when handing over the terminal. The next person should sign in with their own credentials.")]),
("Venue and guest setup","Portal > Floor, Counters & QR / Guests",[
("Venue","Authorized managers open Floor, Counters & QR. Review dining areas, tables, rooms and counters or kitchen stations."),
("QR","Use Preview Menu to check the guest view. Copy Link or Print Universal QR as appropriate. Test the printed code before placing it."),
("Guest registration","Open Guests and select + Guest. Enter the requested details and respect the Receive Offers choice."),
("Offers","Select New Offer to create a voucher. Choose the discount type and check its value. Store the generated code securely.")]),
("Reports and oversight","Portal > Shifts / Shift Cash",[
("Review shifts","Use Shifts to review opening and closing records where permitted. Compare counted cash with expected amounts."),
("Shift Cash","Open Shift Cash. Review Summary and Detailed views for sales, collections, unpaid bills and staff balances."),
("Investigate","Check the date, venue and payment breakdown before escalating a discrepancy. Use Audit Log for account and system events if authorized."),
("Offline","If the POS shows offline, follow the Offline till prompt and local authorization rules. Keep transaction references. Reconnect and verify synchronization before re-entering sales.")]),
("Operations app","Ops > Scan / Assets / Dispatch / Outbox",[
("Scan","Open Scan and scan the asset tag. Review the matched record before taking an action. Use Gear Request when requesting an item."),
("Assets","Open Assets to review My Items and Requests. Check the asset identity and request status."),
("Dispatch","Authorized staff open Dispatch and choose Dispatch or Return. Confirm the item and recipient before recording movement."),
("Outbox","Open Outbox to inspect queued work. Restore connectivity and refresh to check delivery. Escalate entries that remain pending.")]),
("Client app and support","Client > Invoices / Statement",[
("Client access","Sign in to the Client app. Use Invoices to review billing documents and Statement to review balances. Filter by company or status where available."),
("Portal billing","Authorized staff use Invoices to review the pipeline or open the builder. Check the client, line items and totals before issuing a document."),
("Troubleshooting","If a button is missing, verify the signed-in role and business unit. Ask an administrator to review access. If data looks stale, use Refresh and check connectivity."),
("Support handover","Record the time, device, business unit, screen and transaction reference. Never include passwords or PINs in a support message.")])
]
# Minimal vector PDF writer
W,H=595,842
objs=[]
def obj(b):
    objs.append(b if isinstance(b,bytes) else b.encode('latin1','replace')); return len(objs)
obj('<< /Type /Catalog /Pages 2 0 R >>')
obj('')
obj('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>')
obj('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>')
ids=[]
def esc(s): return s.replace('\\','\\\\').replace('(','\\(').replace(')','\\)')
for n,(title,sub,sections) in enumerate(pages,1):
    c=[]
    def rect(x,y,w,h,color):
        c.append(f'{color} rg {x} {y} {w} {h} re f')
    def txt(x,y,size,s,b=False,col='0.12 0.17 0.24'):
        c.append(f'BT /F{2 if b else 1} {size} Tf {col} rg 1 0 0 1 {x} {y} Tm ({esc(s)}) Tj ET')
    rect(0,730,W,112,'0.06 0.15 0.27')
    txt(38,809,10,'MAGIQUE  /  USER TRAINING',True,'0.55 0.8 1')
    txt(38,776,25,title,True,'1 1 1')
    txt(38,750,11,sub,False,'0.8 0.88 1')
    rect(38,675,519,40,'0.88 0.93 1')
    txt(50,691,11,sub,True,'0.06 0.25 0.55')
    refs=['1-11','2','2','2','3-4','4-5','7-9','7-9','9','6','4-5','10','11']
    txt(40,60,9,'Interface reference: Figure '+refs[n-1],True,'0.06 0.25 0.55')
    labels=[
      ['Portal','POS','Operations','Client'],
      ['Bartender','Waiter','Cashier','Manager'],
      ['Users & Access','Add Staff','Review','Submit'],
      ['Staff row','Role & Access','Edit'],
      ['Menu & Stock','Add Item','Add Menu Item'],
      ['Receive Stock','Approve','Dispatch'],
      ['Order','Select location','Send'],
      ['Queue','Ticket','Status'],
      ['Cashier','Payment','Close Shift'],
      ['Floor, Counters & QR','Preview Menu','Guests'],
      ['Shifts','Shift Cash','Detailed'],
      ['Scan','Assets','Dispatch','Outbox'],
      ['Invoices','Statement','Refresh']
    ][n-1]
    x=40
    for label in labels:
        width=14+len(label)*5.8
        rect(x,630,width,28,'0.12 0.32 0.65')
        txt(x+7,640,9,label,True,'1 1 1')
        x+=width+12
    txt(40,613,8,'Navigation map - simplified controls',False,'0.3 0.4 0.55')
    y=587
    for heading,body in sections:
        rect(38,y-3,4,15,'0.12 0.38 0.78')
        txt(50,y,13,heading,True)
        y-=20
        for line in textwrap.wrap(body,width=88):
            txt(50,y,10.5,line); y-=15
        y-=15
    rect(38,43,519,1,'0.75 0.8 0.86')
    txt(38,27,9,'Magique Business OS  |  Training reference')
    txt(505,27,9,f'{n} / {len(pages)}')
    stream='\n'.join(c).encode('latin1','replace')
    sid=obj(b'<< /Length '+str(len(stream)).encode()+b' >>\nstream\n'+stream+b'\nendstream')
    pid=obj(f'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 {W} {H}] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents {sid} 0 R >>')
    ids.append(pid)

# Actual Flutter-rendered widgets, captured with the headless test runner.
figures=[
('portal-login','Portal sign-in','Choose PIN or Google sign-in. Use EN / SW to change language.'),
('staff','Staff registration','Enter name and email, select a role and business unit, then register. Scroll for additional fields.'),
('product','Add Menu Item','Enter Item Name, select a category and click Next for Price & Stock.'),
('stock','Menu & Stock','Search for an item or counter. Select an item to review stock and available actions.'),
('receive','Receive Stock','Use the receive action in the page header. Review delivery rows before approving.'),
('venue','Floor, Counters & QR','Review venue configuration. Preview Menu and print or copy the venue QR where available.'),
('floor-map','POS floor view','Select a table or New Order. Check the location before adding items.'),
('pos-login','POS sign-in','Use the terminal sign-in options shown. A provisioned terminal may show staff tiles and a PIN keypad.'),
('pos-floor','POS order workspace','Select a location and search for products. The right panel displays the current tab.'),
('ops','Operations app','Select Scan, Assets, Dispatch or Outbox from the navigation. Scan Tag and Asset Request are available here.'),
('client','Client app','Use the document and statement views to review your account. Available records depend on your login.')
]
def jpeg_size(data):
    i=2
    while i<len(data):
        if data[i]!=255: i+=1; continue
        marker=data[i+1]; i+=2
        if marker in (0xD8,0xD9): continue
        length=int.from_bytes(data[i:i+2],'big')
        if marker in (0xC0,0xC1,0xC2,0xC3):
            return int.from_bytes(data[i+5:i+7],'big'),int.from_bytes(data[i+3:i+5],'big')
        i+=length
    raise ValueError('Invalid JPEG')
for idx,(name,title,caption) in enumerate(figures,1):
    jpg=(out/(name+'.jpg')).read_bytes()
    iw,ih=jpeg_size(jpg)
    imgid=obj(b'<< /Type /XObject /Subtype /Image /Width '+str(iw).encode()+b' /Height '+str(ih).encode()+b' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length '+str(len(jpg)).encode()+b' >>\nstream\n'+jpg+b'\nendstream')
    c=[]
    rect(0,740,595,102,'0.06 0.15 0.27')
    txt(38,808,10,'MAGIQUE  /  ACTUAL INTERFACE',True,'0.55 0.8 1')
    txt(38,770,23,title,True,'1 1 1')
    scale=min(519/iw,570/ih)
    dw,dh=iw*scale,ih*scale
    x=(595-dw)/2; y=710-dh
    c.append(f'q {dw:.2f} 0 0 {dh:.2f} {x:.2f} {y:.2f} cm /Im1 Do Q')
    yy=y-25
    txt(38,yy,12,'Where to click',True); yy-=19
    for line in textwrap.wrap(caption,85):
        txt(38,yy,10.5,line); yy-=15
    txt(38,55,9,'Flutter interface rendered with training data. Live records and permissions may differ.')
    txt(38,27,9,'Magique Business OS  |  Interface reference')
    txt(475,27,9,f'Figure {idx} / {len(figures)}')
    stream='\n'.join(c).encode('latin1','replace')
    sid=obj(b'<< /Length '+str(len(stream)).encode()+b' >>\nstream\n'+stream+b'\nendstream')
    pid=obj(f'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R /F2 4 0 R >> /XObject << /Im1 {imgid} 0 R >> >> /Contents {sid} 0 R >>')
    ids.append(pid)

objs[1]=f'<< /Type /Pages /Count {len(ids)} /Kids [{" ".join(str(i)+" 0 R" for i in ids)}] >>'.encode()
data=bytearray(b'%PDF-1.4\n'); offsets=[0]
for i,b in enumerate(objs,1):
    offsets.append(len(data)); data.extend(f'{i} 0 obj\n'.encode()+b+b'\nendobj\n')
xref=len(data); data.extend(f'xref\n0 {len(offsets)}\n0000000000 65535 f \n'.encode())
for o in offsets[1:]: data.extend(f'{o:010d} 00000 n \n'.encode())
data.extend(f'trailer\n<< /Size {len(offsets)} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF'.encode())
(out/'Magique-Bar-Training.pdf').write_bytes(data)

