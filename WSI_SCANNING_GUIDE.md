# Whole Slide Imaging (WSI) Scanning Guide

## Overview

Whole Slide Imaging (WSI) is a digital pathology technology that converts glass slides into high-resolution digital images. This guide explains how to use the WSI scanning workflow in the X-PATH system.

---

## Table of Contents

1. [Introduction to WSI](#introduction-to-wsi)
2. [Prerequisites](#prerequisites)
3. [Step-by-Step Workflow](#step-by-step-workflow)
4. [Quality Control](#quality-control)
5. [Troubleshooting](#troubleshooting)
6. [Best Practices](#best-practices)

---

## Introduction to WSI

### What is Whole Slide Imaging?

Whole Slide Imaging (WSI) is the process of digitizing entire glass microscope slides at high magnification. The resulting digital images can be:
- Viewed on computer screens
- Shared electronically
- Analyzed using AI tools
- Archived digitally
- Reviewed remotely by pathologists

### Benefits

- **Digital Archiving**: Reduces physical storage needs
- **Remote Review**: Pathologists can review cases from anywhere
- **AI Integration**: Enables computer-aided diagnosis
- **Collaboration**: Multiple pathologists can review the same slide simultaneously
- **Education**: Easy sharing for teaching and training

---

## Prerequisites

Before scanning a slide, ensure:

1. ✅ **Slide QC Status**: The slide must have QC status = `passed` (from Histology workflow)
2. ✅ **Staining Complete**: Slide must be stained and QC approved
3. ✅ **Scanner Available**: Physical scanner must be ready and calibrated
4. ✅ **User Permissions**: User must have appropriate role (histology_tech, pathologist, or admin)

### Slide Requirements

- Slide must exist in the system
- Slide must be linked to a block
- Block must be linked to an accession
- Accession must be linked to an order
- Order must have patient information

---

## Step-by-Step Workflow

### Accessing the WSI Scanning Screen

1. Navigate to **Digital Pathology** from the main menu
2. The screen shows:
   - **Left Panel**: WSI scanning interface
   - **Right Panel**: 
     - Top: Slides ready for scanning
     - Bottom: Recently scanned WSIs

### Starting the WSI Scanning Wizard

1. Click **"Start WSI Scanning Wizard"** button in the left panel
2. Or scan/enter a slide ID in the search field and press Enter
3. The wizard will open automatically when a valid slide is found

---

## Step 1: Verify Slide

### Purpose
Confirm the slide is correct and ready for scanning.

### What Happens
- System displays slide information:
  - Slide ID
  - Patient name
  - Accession ID
  - Block ID
  - Staining type
  - QC status

### Actions Required
1. **Review the slide information** displayed
2. **Physically verify** the slide matches the information shown
3. Click **"Verify Slide"** button

### What to Check
- ✅ Slide ID matches the barcode
- ✅ Patient name is correct
- ✅ Staining type matches (H&E, special stains, etc.)
- ✅ Slide is clean and properly mounted
- ✅ No visible damage or contamination

### After Verification
- System confirms verification
- Automatically proceeds to Step 2

---

## Step 2: Scanner Setup

### Purpose
Configure scanner settings before scanning.

### Required Information

#### Scanner ID *
- Enter the identifier for the scanner being used
- Examples: `SCANNER-001`, `Aperio-AT2`, `Leica-GT450`
- This is required for tracking and quality control

#### Magnification *
- Select the scanning magnification:
  - **10x**: Overview scans, lower resolution
  - **20x**: Standard diagnostic scans
  - **40x**: High-resolution diagnostic scans (most common)
  - **60x**: Very high resolution for detailed analysis

**Recommendation**: Use 40x for most diagnostic cases.

#### Scan Mode
- **Fast**: Lower quality, faster scanning
  - Use for: Quick previews, non-critical cases
  - Quality: Good
  - Speed: Fast
  
- **Standard**: Balanced quality and speed (Recommended)
  - Use for: Most diagnostic cases
  - Quality: Excellent
  - Speed: Moderate
  
- **High Quality**: Best quality, slower scanning
  - Use for: Critical cases, research, publications
  - Quality: Exceptional
  - Speed: Slow

### Actions Required
1. Enter **Scanner ID**
2. Select **Magnification** (typically 40x)
3. Choose **Scan Mode** (typically Standard)
4. Click **"Next"** to proceed

### Tips
- Use consistent scanner IDs for tracking
- 40x magnification is standard for most diagnostic work
- Standard mode balances quality and time

---

## Step 3: Scanning

### Purpose
Execute the actual scanning process.

### What Happens During Scanning

The system simulates the scanning process with these stages:

1. **Loading slide into scanner**
   - Physical slide is loaded into the scanner
   - Scanner detects and positions the slide

2. **Calibrating focus**
   - Scanner adjusts focus at multiple points
   - Ensures optimal image quality

3. **Scanning at selected magnification**
   - Scanner captures the slide at chosen magnification
   - Creates multiple image tiles

4. **Capturing image tiles**
   - High-resolution tiles are captured across the slide
   - Each tile is a portion of the full image

5. **Stitching tiles**
   - Tiles are combined into a single seamless image
   - Overlapping regions are aligned and merged

6. **Applying compression**
   - Image is compressed for storage efficiency
   - Maintains diagnostic quality

7. **Generating WSI file**
   - Final WSI file is created
   - File path is generated and stored

### Progress Tracking

- **Progress Bar**: Shows scanning progress (0-100%)
- **Status Messages**: Real-time updates on current stage
- **Time Estimate**: Approximate time remaining

### Actions Required
1. Click **"Start Scanning"** button
2. **Wait for completion** (do not close the wizard)
3. System automatically proceeds to Step 4 when complete

### Typical Duration
- **Fast Mode**: 2-5 minutes
- **Standard Mode**: 5-10 minutes
- **High Quality Mode**: 10-20 minutes

*Note: Actual time depends on slide size and scanner model*

---

## Step 4: Quality Control

### Purpose
Review the scanned image and ensure quality standards.

### Required Information

#### Focus Score
- Enter a score from **0.00 to 1.00**
- **1.00**: Perfect focus throughout
- **0.80-0.99**: Good focus, minor issues
- **0.60-0.79**: Acceptable, some areas out of focus
- **< 0.60**: Poor focus, may need rescanning

**How to Assess Focus:**
- Zoom into different areas of the image
- Check if tissue details are sharp
- Look for blurry regions
- Verify edges are crisp

#### QC Status *
- **Passed**: Image meets quality standards
  - Use when: Focus is good, no artifacts, tissue intact
- **Failed**: Image does not meet standards
  - Use when: Poor focus, significant artifacts, tissue damage

#### QC Flags
Select any issues found:
- **Focus Issues**: Areas out of focus
- **Tissue Folds**: Folds or wrinkles in tissue
- **Artifacts**: Foreign objects, bubbles, debris
- **Poor Staining**: Inadequate or uneven staining
- **Tissue Loss**: Missing tissue sections
- **Contamination**: Foreign material on slide

#### QC Notes
- Add any additional observations
- Document specific problems
- Note areas of concern

### Actions Required
1. **Review the scanned image** (in WSI viewer)
2. **Enter Focus Score** (0.00-1.00)
3. **Select QC Status** (Passed or Failed)
4. **Flag any issues** using QC Flags
5. **Add QC Notes** if needed
6. Click **"Next"** to proceed

### Quality Standards

**Passed Criteria:**
- Focus score ≥ 0.80
- No major artifacts
- Tissue intact and properly stained
- No significant tissue loss

**Failed Criteria:**
- Focus score < 0.60
- Major artifacts present
- Significant tissue damage
- Poor staining quality

### What Happens if QC Fails?

- WSI record is still created
- QC status is marked as "failed"
- Order status may not update to "scanned"
- Slide may need to be rescanned
- Pathologist review may be delayed

---

## Step 5: Review & Save

### Purpose
Final review before saving the WSI record.

### Information Displayed

#### Slide Information
- Slide ID
- Accession ID
- Block ID

#### Scan Settings
- Scanner ID
- Magnification
- Scan Mode

#### Quality Control
- QC Status
- Focus Score
- QC Flags
- QC Notes

#### WSI File
- File Path
- Scan Date/Time

### Actions Required
1. **Review all information** carefully
2. **Verify accuracy** of all fields
3. Click **"Save WSI"** to complete

### What Happens When Saved

1. **WSI Record Created**
   - WSI metadata is saved to database
   - File path is stored (file remains external)
   - Scanner settings are recorded
   - QC information is saved

2. **Order Status Updated**
   - Order status changes to `scanned`
   - Case becomes available for pathologist review

3. **Workflow Continuation**
   - Case appears in Pathologist Review screen
   - Pathologist can now review the digital slide

4. **Wizard Closes**
   - Returns to Digital Pathology screen
   - Recent WSIs list is refreshed

---

## Quality Control

### Focus Assessment

**Excellent Focus (0.90-1.00)**
- All areas sharp and clear
- Cell details visible
- No blurry regions
- Ready for diagnosis

**Good Focus (0.80-0.89)**
- Most areas sharp
- Minor blur in edges
- Diagnostic quality maintained
- Acceptable for review

**Acceptable Focus (0.60-0.79)**
- Some areas out of focus
- May need zooming to see details
- Use with caution
- Consider rescanning if critical case

**Poor Focus (< 0.60)**
- Significant blur
- Details not visible
- Not suitable for diagnosis
- **Must rescan**

### Common QC Issues

#### Focus Issues
- **Cause**: Slide not flat, scanner calibration off
- **Solution**: Rescan with proper mounting

#### Tissue Folds
- **Cause**: Tissue not properly flattened during processing
- **Solution**: Note in QC, may need new section

#### Artifacts
- **Cause**: Debris, bubbles, contamination
- **Solution**: Clean slide, rescan if severe

#### Poor Staining
- **Cause**: Inadequate staining protocol
- **Solution**: May need restaining, note in QC

---

## Troubleshooting

### Slide Not Found

**Problem**: "Slide not found" error

**Solutions**:
1. Verify slide ID is correct
2. Check slide exists in Histology workflow
3. Ensure slide QC status is "passed"
4. Verify slide is linked to a block

### Scanner Not Responding

**Problem**: Scanner setup fails

**Solutions**:
1. Verify scanner is powered on
2. Check scanner connection
3. Restart scanner software
4. Contact IT support

### Scanning Stuck

**Problem**: Progress bar stops, no completion

**Solutions**:
1. Wait 2-3 minutes (may be slow)
2. Check scanner status
3. Cancel and restart
4. Verify slide is properly loaded

### Poor Image Quality

**Problem**: Blurry or artifact-filled images

**Solutions**:
1. Check slide mounting
2. Clean slide surface
3. Verify scanner calibration
4. Try different scan mode
5. Rescan if necessary

### Save Fails

**Problem**: "Error saving WSI" message

**Solutions**:
1. Check database connection
2. Verify user permissions
3. Ensure all required fields are filled
4. Try again
5. Contact support if persists

---

## Best Practices

### Before Scanning

1. **Verify Slide Quality**
   - Check slide is clean
   - Ensure proper mounting
   - Verify staining is adequate

2. **Prepare Scanner**
   - Calibrate if needed
   - Clean scanner components
   - Verify adequate storage space

3. **Organize Workflow**
   - Batch similar slides
   - Use consistent settings
   - Document any issues

### During Scanning

1. **Monitor Progress**
   - Watch for errors
   - Note any issues
   - Don't interrupt process

2. **Quality Check**
   - Review focus carefully
   - Flag all issues
   - Be thorough in QC

### After Scanning

1. **Verify Results**
   - Check WSI appears in list
   - Verify file path is correct
   - Confirm order status updated

2. **Document Issues**
   - Note any problems
   - Report scanner issues
   - Update procedures if needed

### Workflow Optimization

1. **Batch Processing**
   - Scan multiple slides with same settings
   - Use consistent scanner ID
   - Group by magnification

2. **Quality Standards**
   - Maintain consistent QC criteria
   - Document exceptions
   - Review failed scans regularly

3. **Training**
   - Train all operators
   - Standardize procedures
   - Regular quality audits

---

## File Storage

### WSI File Location

- **Storage**: External file system or network storage
- **Format**: Typically .svs, .ndpi, .vms, or .tif
- **Size**: 100MB - 5GB per slide (depends on magnification and mode)

### Database Storage

- **Metadata Only**: Database stores path, settings, QC info
- **Not Stored**: Actual image files remain external
- **Benefits**: Faster queries, smaller database, flexible storage

### Accessing WSI Files

- Files are accessed via the stored path
- WSI viewer opens files from the path
- Pathologists can view in review screen

---

## Integration with Workflow

### Workflow Position

WSI scanning occurs after:
1. ✅ Histology processing
2. ✅ Sectioning (slides created)
3. ✅ Staining
4. ✅ QC approval

WSI scanning enables:
1. ✅ Pathologist review
2. ✅ Digital diagnosis
3. ✅ Report generation
4. ✅ Archiving

### Status Updates

- **Before Scanning**: Order status = `stained`
- **After Scanning**: Order status = `scanned`
- **After Review**: Order status = `under_review`
- **After Report**: Order status = `reported`

---

## Support and Resources

### Getting Help

- **Help Button**: Click camera icon in Digital Pathology screen
- **User Guide**: This document
- **IT Support**: Contact for technical issues
- **Training**: Request from supervisor

### Additional Resources

- Scanner manufacturer documentation
- Digital pathology best practices
- Quality control guidelines
- Troubleshooting guides

---

## Summary

The WSI scanning workflow is a 5-step process:

1. **Verify Slide** - Confirm slide identity and readiness
2. **Scanner Setup** - Configure scanner settings
3. **Scanning** - Execute the scan process
4. **Quality Control** - Review and assess image quality
5. **Review & Save** - Final check and save WSI record

Each step is critical for ensuring high-quality digital slides that support accurate diagnosis.

**Remember**: Quality control is essential. Take time to properly assess each scan before saving.

---

*Last Updated: 2024*
*Version: 1.0*
