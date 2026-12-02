![Hall Ji logo](Hall-Ji-logo.png)

# Hall Ji

**Wedding Hall Management System**

Manages hall bookings, dates, packages, catering and payments of a wedding or function hall.

Hall Ji runs on **Android phones** and **Windows PCs**, keeps working **without internet**, and shares your organisation's data safely between everyone who uses it.

---

## Who is it for?

Everyone in your organisation gets a role, and sees only what that role needs.

| Role | What they can do |
|---|---|
| **Organisation Admin** | Everything: halls, bookings, payments, users and reports. |
| **Hall Manager** | All data, rates, refunds, reports. |
| **Booking Clerk** | Enquiries, bookings and services. |
| **Accountant** | Advance, instalments, balance and receipts. |
| **Customer** | Own booking, services and payments. |

---

## What you can manage

Hall Ji has 5 main areas:

- **Halls and rates**
- **Enquiries**
- **Bookings**
- **Catering and services**
- **Payments and receipts**

### Halls and rates

**You record:** Hall name, Capacity (guests), AC type, Rooms available, Morning rent, Evening rent, Full day rent, Status.
- **AC type:** AC / Non-AC
- **Status:** Active / Closed
- **Colour-coded rows:** light red when overdue or expired, orange when due soon, green when fine.
- **Shows what belongs to it:** bookings, on the same screen.

### Enquiries

**You record:** Customer, Mobile, Function, Date wanted, Session, Hall, Guests expected, Quote given, Follow-up date, Status, Notes.
- **Function:** Wedding / Reception / Engagement / Birthday / Corporate / Other
- **Session:** Morning / Evening / Full day
- **Status:** New / Quoted / Converted / Lost
- **Linked to:** hall, so you pick them from a list instead of retyping.
- **Colour-coded rows:** light red when overdue or expired, orange when due soon, green when fine.
- **One-tap actions:** “Quoted”, “Lost”. Available to: Organisation Admin, Hall Manager, Booking Clerk.

### Bookings

**You record:** Customer, Customer mobile (logs in with this), Function, Function date, Session, Hall, Guests expected, Package, Hall rent, Services total, Discount, Total, Paid so far, Balance, Status, Hold until (tentative) and 1 more.
- **Function:** Wedding / Reception / Engagement / Birthday / Corporate / Other
- **Session:** Morning / Evening / Full day
- **Package:** Hall only / Basic / Standard / Premium
- **Status:** Tentative / Confirmed / Completed / Cancelled
- **Linked to:** hall, so you pick them from a list instead of retyping.
- **Numbered automatically:** HAL-yyyy-nnn.
- **Colour-coded rows:** light red when overdue or expired, orange when due soon, green when fine.
- **Shows what belongs to it:** services, payments, on the same screen.
- **One-tap actions:** “Confirm”, “Completed”, “Cancel”. Available to: Organisation Admin, Hall Manager, Booking Clerk.

### Catering and services

**You record:** Booking, Type, Caterer / vendor, Menu / details, Amount.
- **Type:** Catering / Decoration / Sound / Generator / Extra rooms / Other
- **Linked to:** booking, so you pick them from a list instead of retyping.
- **Colour-coded rows:** light red when overdue or expired, orange when due soon, green when fine.

### Payments and receipts

**You record:** Booking, Type, Amount, Payment mode, Date, Notes.
- **Type:** Advance / Instalment / Balance / Deposit / Refund
- **Payment mode:** Cash / UPI / Cheque / Bank transfer / Card
- **Linked to:** booking, so you pick them from a list instead of retyping.
- **Numbered automatically:** RCT-yyyy-nnn.
- **Colour-coded rows:** light red when overdue or expired, orange when due soon, green when fine.

### Highlights

Beyond simple record keeping, Hall Ji includes:

- Halls with rent per session.
- Enquiries with follow-up.
- Bookings with tentative holds that expire.
- No double booking of date + session (full day blocks both).
- Capacity check.
- Catering / services.
- Advance / instalment / balance payments with receipts.
- Customer login by mobile.

---

## Alerts that tell you what needs attention

Rows are colour-coded, and an alerts screen lists everything that needs attention. It is worked out on your own device, so it works offline too.

- 🔴 **Light red**: Balance overdue / hold expired. Payment unpaid past due date or tentative hold expired.
- 🟠 **Orange**: Function soon. Function or balance due within the alert period.
- 🟢 **Green**: Confirmed. Booked and paid.

---

## Dashboard, search and reports

- **Dashboard:** the figures that matter at a glance, items that need attention, and shortcuts to every area.
- **Search:** one search box across everything you are allowed to see.
- **6 ready-made reports:**

  - Availability calendar
  - Bookings
  - Balance dues
  - Payments and receipts
  - Catering and services
  - Enquiries

  Choose a report and a period, view it on screen, or download it as **Excel, PDF or CSV**.

---

## Who can see and change what

*Edit* means the role can add and change records; *View* means read-only.

| Module | Organisation Admin | Hall Manager | Booking Clerk | Accountant | Customer |
|---|---|---|---|---|---|
| Halls and rates | Edit | Edit | View | View | View |
| Enquiries | Edit | Edit | Edit | View | – |
| Bookings | Edit | Edit | Edit | View | View |
| Catering and services | Edit | Edit | Edit | View | View |
| Payments and receipts | Edit | Edit | Edit | Edit | View |

People can be assigned to specific branches, and then see only the records of the branches they belong to. This is checked on the device **and again** in the organisation's shared sheet, so hiding a screen is never the only protection.

---

## Works without internet

Every phone and PC keeps its own copy of your data. You can add and change records anywhere, with or without a connection. When the internet is available, the app shares changes with your organisation's **own Google Sheet**, which holds the shared copy. There is no other server and no subscription server to depend on.

If two people change the same record at the same time, the app shows both versions **side by side** and lets you choose which to keep. Nothing is overwritten silently.

---

## Signing in (no passwords to remember)

1. **The administrator sets up the organisation once.** Choose *I am the admin*, enter your mobile number, name and organisation name, and connect the organisation's own Google Sheet by pasting a small script (an in-app guide walks you through it, with a *Copy script* button). The organisation is created and an **invite code** is shown.
2. **Each team member asks for access.** Choose *I am a user*, enter your mobile number, name and the invite code, and tap *Request access*.
3. **The administrator approves** the request under *Users & roles* and gives the person one or more roles.
4. From then on the app **opens straight in**. Each approved device keeps its own secret key; the shared sheet stores only a fingerprint of it.

The administrator can approve or reject requests, change roles, disable a person who has left, sign everyone out of every device, and recover the organisation on a new phone or PC with the admin key.

---

## Backup, history and your data

- **Password-protected backups:** create an encrypted backup of everything on your device, store it wherever you like, and check that it can be restored.
- **Change history:** an audit log records who changed what, and when.
- **Your own logo and organisation name:** the administrator can set them in the app.
- **Your data is yours:** it lives on your devices and in your own Google Sheet.

---

## Where things stand today

The **Android app** and the **Windows app** are both built (27 Nov 2026) and have passed our automated checks of the screens, forms, reports and business rules, and of the permission rules in the shared sheet.

**What this means for you**

- The Android app is a ready-to-install file and the Windows app is a ready-to-run folder. Neither is in the Google Play Store or the Microsoft Store yet.
- We have not yet tried them on real devices in the field. If you would like to pilot it with your team, contact us.

---

## Frequently asked questions

**Do we need internet to use Hall Ji?**  
No. Everything works offline. Internet is only needed to share changes between devices.

**Where is our data stored?**  
On each device, and in a Google Sheet that belongs to your organisation. We do not keep your data on our servers.

**Can several people use it at once?**  
Yes. Each person is approved by the administrator and given a role. Changes are shared when devices connect.

**What if someone leaves the organisation?**  
The administrator disables the account, and can sign that person out of every device.

**We have more than one branch. Can each see its own records?**  
Yes. Assign people to a branch and they see only that branch's records.

**Can I take my data out?**  
Yes. Every report can be downloaded as Excel, PDF or CSV, and encrypted backups can be created at any time.

**Is there an iPhone version?**  
Not yet. Today there are Android and Windows apps.
