# Task #12: Community Tune Library (Upload) - Demo Guide

## Quick Demo (5 minutes)

### Prerequisites
- Xcode installed
- Project compiled successfully
- No hardware required (uses mock service)

### Step-by-Step Demo

#### 1. Launch the App
```bash
cd /Users/andrewdesena/esc-tuner/ios
open Package.swift
# Or open in Xcode and run
```

#### 2. Sign In
- Navigate to **Account** tab
- Tap **Sign In**
- Use demo credentials:
  - Email: `test@esctuner.com`
  - Password: `password123`
- Tap **Sign In**

#### 3. Access Your Uploaded Tunes
- From Account screen, tap **My Uploaded Tunes**
- Initially, you'll see an empty state (no uploads yet)

#### 4. Upload Your First Tune
- Tap the **+** button (top right)
- Fill in the upload form:
  - **Title**: "My First Community Tune"
  - **Description**: "A great tune for beginners to learn from"
  - **Vehicle Type**: Select "Basher" from dropdown
- Tap **Upload to Community Library**
- Wait for upload to complete (simulated delay)
- Success message appears: "Successfully uploaded 'My First Community Tune' to the community library!"

#### 5. Verify Tune Appears in Your Uploads
- Return to "My Uploaded Tunes" screen
- You should see your uploaded tune in the list
- Statistics section shows:
  - Total Uploads: 1
  - Total Downloads: 0
  - Most Popular: (your tune)

#### 6. View Tune Details
- Tap your uploaded tune
- See detailed view with:
  - Title and description
  - Upload date
  - Download count
  - All parameters
  - Vehicle type and motor specs
  - "Uploaded by you" attribution

#### 7. Check Community Library
- Navigate back to **Tune Library** (from Account)
- Search for your tune title
- Your tune appears in the community library
- Attribution shows your name (from authentication)

#### 8. Upload Multiple Tunes
- Tap **+** again
- Upload another tune with different:
  - Title
  - Description
  - Vehicle type
- See statistics update (Total Uploads: 2)

#### 9. Delete a Tune
- In "My Uploaded Tunes", swipe left on a tune
- Or tap the tune and tap "Delete Tune"
- Confirm deletion
- Tune removed from your uploads
- Tune removed from community library

#### 10. Try Validation Errors
- Start uploading a new tune
- Leave title empty
- See validation error: "Title is required"
- Enter title that's too short (< 3 chars)
- See error: "Title must be at least 3 characters"
- Enter description that's too short (< 10 chars)
- See error: "Description must be at least 10 characters"
- Fix errors and upload successfully

## Demo Scenarios

### Scenario 1: Upload a Crawler Tune
1. Tap **+** to upload
2. Title: "Technical Crawler Setup"
3. Description: "Perfect for rock crawling with precise throttle control"
4. Vehicle Type: "Crawler"
5. Upload
6. See it in your uploads
7. Check community library - it's there with your attribution

### Scenario 2: Upload a Drift Tune
1. Tap **+** to upload
2. Title: "Competition Drift Tune"
3. Description: "Tournament-ready drift setup with smooth power band"
4. Vehicle Type: "Drift"
5. Upload
6. See statistics update

### Scenario 3: View Your Statistics
1. Go to "My Uploaded Tunes"
2. See statistics section:
   - Total Uploads: (count)
   - Total Downloads: (sum of all downloads)
   - Most Popular: (your most downloaded tune)

### Scenario 4: Manage Your Uploads
1. View list of all your tunes
2. Tap a tune to see details
3. See download count
4. Delete a tune if needed
5. See list update

### Scenario 5: Attribution Verification
1. Upload a tune
2. Go to community library
3. Find your tune
4. See "by YourName" attribution
5. Others can see who shared it

## Test the Code

### Run All Tests
```bash
cd /Users/andrewdesena/esc-tuner/ios
swift test
```

### Run Only Upload Tests
```bash
swift test --filter TuneUpload
```

### Run All Tune Library Tests
```bash
swift test --filter TuneLibrary
swift test --filter TuneUpload
```

### Expected Test Results
- ✅ 33+ tests pass
- ✅ All upload service tests pass
- ✅ All view model tests pass
- ✅ All model tests pass

## What to Show

### Key Features to Demonstrate
1. **Upload**: Show the upload form and successful upload
2. **Attribution**: Point out who shared each tune
3. **Validation**: Demonstrate real-time validation errors
4. **Management**: Show viewing and deleting uploads
5. **Statistics**: Show upload and download counts
6. **Integration**: Show tune appearing in community library

### Talking Points
- "Users can share their tunes with the community"
- "Every tune shows attribution - credit where credit is due"
- "Real-time validation prevents invalid uploads"
- "Users can manage their uploads - view, edit, delete"
- "Statistics show how many downloads each tune has received"
- "Integration with authentication from Task #9"
- "Integration with tune library from Task #11"
- "Ready for production backend integration"

## Troubleshooting Demo Issues

### Issue: "You must be logged in to upload tunes"
**Solution**: Make sure you're logged in. Use demo account: test@esctuner.com / password123

### Issue: Validation errors won't clear
**Solution**: 
- Make sure all fields meet requirements:
  - Title: 3-100 characters
  - Description: 10-1000 characters
  - Profile: must have name, description, and parameters
- Check the validation error messages for specific issues

### Issue: Upload fails
**Solution**: 
- This shouldn't happen with mock service
- Check you're logged in
- Verify all validation errors are cleared
- Try a different tune

### Issue: Tune doesn't appear in community library
**Solution**: 
- Refresh the community library
- Check filters aren't too restrictive
- Clear all filters and search again

### Issue: Tests fail
**Solution**:
- Make sure all files are in place
- Check Swift version (should be 5.9+)
- Clean build folder: Product → Clean Build Folder

## Demo Script (For Presentations)

```
1. "Let me show you the Community Tune Library Upload feature"
2. [Sign in with demo account]
3. "Once authenticated, users can upload their tunes to share with the community"
4. [Navigate to My Uploaded Tunes]
5. "This is where users manage their uploaded tunes"
6. [Tap + to upload]
7. "Users fill in tune information: title, description, and vehicle type"
8. [Fill in form fields]
9. "Real-time validation ensures data quality"
10. [Show validation errors, then fix them]
11. [Tap Upload]
12. "The tune is uploaded to the community library"
13. [Show success message]
14. "Notice the attribution - it shows who shared the tune"
15. [Go to community library]
16. "The tune appears here with full attribution"
17. [Show tune in library]
18. "Users can see download counts and manage their uploads"
19. [Show statistics]
20. "This integrates with our authentication system from Task #9"
21. "And integrates with the tune library from Task #11"
22. "Ready for production backend integration"
```

## Success Criteria

✅ All files present and verified  
✅ 33+ tests passing  
✅ Demo flow works without errors  
✅ Upload functionality works  
✅ Attribution displays correctly  
✅ Validation works  
✅ Management features work  
✅ Integration with authentication works  
✅ Integration with tune library works  

## Support

For issues or questions:
1. Check TASK_12_IMPLEMENTATION_SUMMARY.md for detailed documentation
2. Run tests to verify implementation
3. Review test file for usage examples
4. Check console for error messages

---

**Demo Account**: test@esctuner.com / password123  
**Test Command**: swift test --filter TuneUpload  
**Documentation**: docs/TASK_12_IMPLEMENTATION_SUMMARY.md