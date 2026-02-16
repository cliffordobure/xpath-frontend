# X-PATH LIMS System Workflow Guide

## Overview
X-PATH is a Histopathology Laboratory Information Management System that manages the complete lifecycle of tissue biopsy cases from order creation to final disposal. This guide explains how the system works step-by-step.

---

## 1. **Order Creation & Patient Management**

### Where Orders Come From:
- **Clinicians** create orders through the system
- Orders can be created manually or via OCR (Optical Character Recognition) from paper requisitions
- Each order requires:
  - Patient information (or link to existing patient)
  - Test type (e.g., "Breast Biopsy", "Skin Lesion")
  - Clinical notes
  - Priority level (routine, urgent, stat)

### Patient Management:
- **Patients** are stored in the `patients` table with:
  - Patient ID (unique identifier)
  - Name, DOB, gender, contact info
- Patients can be searched and reused for multiple orders
- One patient can have multiple orders over time

### Order Status at Creation:
- **Status:** `order_created`
- **Location:** Orders Screen (`/orders`)
- **Next Step:** Financial clearance required

---

## 2. **Financial Control**

### Purpose:
- Ensures payment is received before processing
- Tracks all financial transactions
- Manages insurance claims

### Workflow:
1. Orders with status `order_created` appear in **Financial Control** screen
2. Orders are placed on **Financial Hold** (`financial_hold` status)
3. Payment is processed:
   - Payment method: Cash, M-Pesa, Card, Insurance, Other
   - Insurance details captured if applicable
4. Once payment is confirmed:
   - Status changes to `financially_cleared`
   - Order is ready for sample pickup

### Key Features:
- Payment tracking
- Refund management
- Financial audit trail
- **Location:** Financial Screen (`/financial`)

---

## 3. **Courier & Chain of Custody**

### Purpose:
- Tracks sample pickup and delivery
- Maintains immutable chain of custody log
- Ensures sample integrity

### Workflow:
1. Orders with status `financially_cleared` are ready for pickup
2. **Courier** scans/enters Order ID
3. Records **Pickup Event:**
   - Location (optional)
   - Timestamp
   - Courier ID
   - GPS coordinates (if available)
4. Sample is transported to lab
5. Records **Delivery Event:**
   - Delivery location
   - Timestamp
   - Chain of custody updated

### Status Updates:
- After delivery: Status changes to `sample_in_transit` → `received`

### Key Features:
- Immutable audit trail
- GPS tracking (optional)
- Location logging
- **Location:** Courier Screen (`/courier`)

---

## 4. **Receiving & Accessioning**

### Purpose:
- Verifies sample receipt
- Creates unique Accession ID
- Links sample to order

### Workflow:
1. **Receiving Technician** scans/enters Order ID
2. System verifies:
   - Order exists
   - Status is `received`
3. System generates **Accession ID:**
   - Format: `XP-YY-NNNNNN` (e.g., XP-24-000001)
   - Unique per order
4. Accession record created:
   - Links to order
   - Records received date/time
   - Records receiving technician
5. Status updates to `accessioned`

### Key Features:
- Automatic Accession ID generation
- Order verification
- Barcode scanning support
- **Location:** Receiving Screen (`/receiving`)

---

## 5. **Histology Workflow**

### Purpose:
- Processes tissue through multiple stages
- Creates blocks and slides
- Tracks each step with QC

### Workflow Stages:

#### **A. Grossing**
- **Accessions** with status `accessioned` are ready
- **Grossing Technician:**
  - Scans Accession ID
  - Records gross description (tissue appearance)
  - Specifies number of blocks to create
  - Can use dictation for notes
- Creates **Specimen Parts** and **Blocks**
- Status updates to `grossed`

#### **B. Processing**
- Blocks are processed through automated processors
- Records:
  - Processor ID
  - Start/end times
  - Reagent lots
  - Program name
- Status updates to `processing`

#### **C. Embedding**
- Blocks are embedded in paraffin
- Records:
  - Embedding medium
  - Embedding date
  - Technician
- Status updates to `embedded`

#### **D. Sectioning**
- Blocks are cut into thin sections
- Creates **Slides** with:
  - Slide ID (unique)
  - Slide number
  - Thickness (micrometers)
  - Microtome ID
  - Sectioning date
- Status updates to `sectioned`

#### **E. Staining**
- Slides are stained (H&E, special stains)
- Records:
  - Staining type
  - Staining date
  - Technician
  - QC status (pending/passed/failed/rejected)
- Status updates to `stained`
- **Only QC-passed slides** proceed to scanning

### Key Features:
- Multi-stage workflow
- QC at each stage
- Barcode tracking
- **Location:** Histology Screen (`/histology`)

---

## 6. **Digital Pathology (WSI Scanning)**

### Purpose:
- Links slides to Whole Slide Images (WSI)
- Stores scanner metadata
- Enables digital review

### Workflow:
1. **QC-passed slides** are ready for scanning
2. **Scanner Operator:**
   - Scans Slide ID
   - Enters WSI path/URL (file stays external)
   - Records scanner metadata:
     - Magnification (10x, 20x, 40x, 60x)
     - Scanner ID
     - Focus score
     - QC flags (focus issues, tissue folds, etc.)
3. WSI record created (metadata only)
4. Status updates to `scanned`

### Key Features:
- External file storage (metadata only in DB)
- Scanner metadata tracking
- AI results integration (placeholder)
- **Location:** Digital Pathology Screen (`/digital-pathology`)

---

## 7. **Pathologist Review**

### Purpose:
- Pathologists review slides/WSIs
- Create diagnostic reports
- Sign and lock reports

### Workflow:
1. **Cases** with status `scanned` appear for review
2. **Pathologist** selects case:
   - Views all slides and WSIs
   - Can open WSI viewer (placeholder)
3. Creates/edits **Report:**
   - Diagnosis (required)
   - Microscopic description
   - Gross description
   - Clinical information
   - Clinician call log
   - Report type: Preliminary, Final, Amended, Addendum
4. **Save Draft:** Saves without signing
5. **Sign & Lock:**
   - Signs report
   - Locks report (no further edits)
   - Status updates to `under_review` → `reported`

### Key Features:
- Report versioning
- Digital signature
- Report locking
- **Location:** Pathologist Review Screen (`/pathologist-review`)

---

## 8. **Report Delivery**

### Purpose:
- Delivers reports to clinicians
- Tracks delivery channels
- Manages delivery status

### Workflow:
1. **Signed reports** appear in Reports screen
2. **Report Delivery:**
   - Generate PDF (placeholder)
   - Email delivery
   - SMS delivery
   - WhatsApp delivery
   - Portal upload
   - EMR API integration
3. Delivery record created:
   - Delivery channel
   - Status: pending → sent → delivered → failed
   - Recipient info
   - Delivery date
4. Status updates to `released`

### Key Features:
- Multiple delivery channels
- Delivery tracking
- PDF generation (placeholder)
- **Location:** Reports Screen (`/reports`)

---

## 9. **Archiving & Disposal**

### Purpose:
- Tracks physical location of slides/blocks
- Logs disposal with audit trail
- Manages retention periods

### Workflow:

#### **A. Archiving**
1. **Archivist** scans Slide ID or Block ID
2. Records archive location:
   - Box number
   - Cabinet number
   - Room number
   - Shelf number
3. Archive record created
4. Status updates to `archived`

#### **B. Disposal**
1. **Disposal Officer** scans Slide ID or Block ID
2. Records disposal details:
   - Disposal method: Incineration, Autoclave, Chemical, Other
   - Disposal date/time
   - Disposal reason
   - Retention period (years)
3. Disposal log created (immutable)
4. Status updates to `disposed`

### Key Features:
- Location tracking
- Disposal audit trail
- Retention period tracking
- **Location:** Archiving Screen (`/archiving`)

---

## Data Hierarchy

The system maintains strict parent-child relationships:

```
Patient
  └── Order (order_number)
        └── Accession (accession_id)
              └── Specimen Part
                    └── Block (block_id)
                          └── Slide (slide_id)
                                └── WSI (metadata only)
```

**Key Points:**
- One patient can have multiple orders
- One order has one accession
- One accession can have multiple specimen parts
- One specimen part can have multiple blocks
- One block can have multiple slides
- One slide can have one WSI

---

## Status Flow Diagram

```
order_created
    ↓
financial_hold
    ↓
financially_cleared
    ↓
sample_in_transit
    ↓
received
    ↓
accessioned
    ↓
grossed
    ↓
processing
    ↓
embedded
    ↓
sectioned
    ↓
stained
    ↓
scanned
    ↓
under_review
    ↓
reported
    ↓
released
    ↓
archived (or disposed)
```

---

## User Roles & Permissions

1. **Clinician:** Create orders, view reports
2. **Courier:** Record pickup/delivery events
3. **Receiving Tech:** Receive and accession samples
4. **Histology Tech:** Process through histology stages
5. **Pathologist:** Review cases, create reports
6. **Archivist:** Archive and dispose items
7. **Admin:** Full system access

---

## Key Features Throughout System

### Barcode Scanning:
- Used at every stage for tracking
- Scans Order ID, Accession ID, Slide ID, Block ID
- Reduces manual entry errors

### QC (Quality Control):
- QC checks at multiple stages
- QC status: pending → passed → failed → rejected
- Only QC-passed items proceed

### Audit Trail:
- Every action is logged
- Workflow events tracked
- Chain of custody maintained
- Immutable disposal logs

### Offline-First:
- SQLite database for local storage
- Works offline
- Syncs to cloud when backend available

---

## Example: Complete Case Journey

1. **Day 1, 9:00 AM:** Clinician creates order for "Breast Biopsy" for Patient "Jane Doe"
2. **Day 1, 9:30 AM:** Financial team processes payment (M-Pesa)
3. **Day 1, 10:00 AM:** Courier picks up sample from clinic
4. **Day 1, 11:00 AM:** Courier delivers sample to lab
5. **Day 1, 11:15 AM:** Receiving tech accessions sample → Accession ID: XP-24-000001
6. **Day 1, 2:00 PM:** Grossing tech grosses tissue → Creates 3 blocks
7. **Day 1, 3:00 PM:** Blocks processed through automated processor
8. **Day 1, 4:00 PM:** Blocks embedded in paraffin
9. **Day 2, 9:00 AM:** Blocks sectioned → Creates 6 slides (2 per block)
10. **Day 2, 10:00 AM:** Slides stained (H&E) → QC passed
11. **Day 2, 11:00 AM:** Slides scanned → WSIs created
12. **Day 2, 2:00 PM:** Pathologist reviews case → Creates report
13. **Day 2, 3:00 PM:** Pathologist signs report
14. **Day 2, 4:00 PM:** Report delivered via email to clinician
15. **Day 2, 5:00 PM:** Slides archived → Box: BOX-001, Cabinet: CAB-05
16. **After 10 years:** Slides disposed via incineration (retention period met)

---

## Database Tables Overview

- **users:** System users and roles
- **patients:** Patient information
- **orders:** Test orders
- **financial_transactions:** Payment records
- **accessions:** Accession records
- **specimen_parts:** Specimen parts
- **blocks:** Tissue blocks
- **slides:** Glass slides
- **wsis:** Whole slide image metadata
- **grossing_records:** Grossing details
- **processing_records:** Processing details
- **qc_logs:** Quality control records
- **reports:** Pathology reports
- **report_deliveries:** Delivery tracking
- **archive_locations:** Archive location records
- **disposal_logs:** Disposal records
- **workflow_events:** Audit trail
- **chain_of_custody:** Custody events

---

## Getting Started

1. **Login:** Use credentials to access system
2. **Dashboard:** View overview of all cases
3. **Create Order:** Start new case from Orders screen
4. **Follow Workflow:** Progress case through each stage
5. **Monitor:** Use Dashboard to track case status

---

## Tips for Users

- **Always scan barcodes** when available to reduce errors
- **Complete QC checks** before proceeding to next stage
- **Sign reports** only when final to lock them
- **Archive items** immediately after scanning
- **Log disposals** with complete details for audit

---

This system ensures complete traceability, quality control, and compliance throughout the entire histopathology workflow!

