# Task #11: Community Tune Library - Demo Guide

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

#### 3. Access Tune Library
- From Account screen, tap **Tune Library**
- You'll see 5 pre-populated community tunes

#### 4. Browse Tunes
- Scroll through the list
- Each tune shows:
  - Title and description
  - Vehicle type badge (Crawler, Basher, Drift, etc.)
  - Motor KV badge
  - Download count
  - Attribution (who shared it)

#### 5. Try Search & Filter
- **Search**: Type "Crawler" in the search bar
- **Filter**: Tap the filter icon (top right)
  - Select vehicle type: "Basher"
  - Adjust KV range slider
  - Choose sort order: "Most Downloaded"
  - Tap **Apply Filters**

#### 6. View Tune Details
- Tap any tune to see details
- View all parameters in the tune
- Check metadata (vehicle type, KV, downloads)
- See attribution and creation date

#### 7. Download a Tune
- On tune detail screen, tap **Download Tune**
- Wait for download to complete (simulated delay)
- Success message appears
- Button changes to "Already Downloaded"

#### 8. Try Downloading Again
- Tap download again
- You'll see: "This tune is already in your profile library"
- This demonstrates duplicate prevention

#### 9. Apply to Vehicle (Demo Mode)
- After downloading, tap **Apply to Vehicle**
- In demo mode, shows: "Tune applied to vehicle (demo mode - no hardware connection)"
- In production, this would connect to WiFi Linker and apply parameters

#### 10. Report a Tune
- On tune detail screen, tap **Report Problem**
- Success message: "Thank you for your report"
- In production, this would send a report to backend

## Demo Scenarios

### Scenario 1: Find a Crawler Tune
1. Tap filter icon
2. Select "Crawler" from vehicle type
3. Tap "Apply Filters"
4. Browse crawler-specific tunes
5. Download "Rock Crawler Precision Tune"

### Scenario 2: Search by Author
1. Type "TrailMaster" in search bar
2. See all tunes by TrailMaster42
3. Browse their collection

### Scenario 3: Sort by Popularity
1. Tap filter icon
2. Select "Most Downloaded" sort order
3. See most popular tunes at top
4. "Aggressive Basher Tune" should be first (289 downloads)

### Scenario 4: Filter by Motor KV
1. Tap filter icon
2. Set KV range: 1000-1500
3. See only low-KV motor tunes
4. Perfect for crawler applications

### Scenario 5: Combined Filters
1. Search for "Precision"
2. Filter by "Crawler" vehicle type
3. Sort by "Newest First"
4. See only recent precision crawler tunes

## Test the Code

### Run All Tests
```bash
cd /Users/andrewdesena/esc-tuner/ios
swift test
```

### Run Only Tune Library Tests
```bash
swift test --filter TuneLibrary
```

### Expected Test Results
- ✅ 29 tests pass
- ✅ All service layer tests pass
- ✅ All view model tests pass
- ✅ All model tests pass

## What to Show

### Key Features to Demonstrate
1. **Browse**: Show the list of community tunes
2. **Search**: Demonstrate text search
3. **Filter**: Show vehicle type and KV filtering
4. **Sort**: Demonstrate popularity sorting
5. **Download**: Show successful download with progress
6. **Attribution**: Point out who shared each tune
7. **Details**: Show parameter breakdown
8. **Duplicate Prevention**: Try downloading twice

### Talking Points
- "Users can discover proven tunes from the community"
- "Search and filter help find the right tune for your vehicle"
- "Download tracking prevents duplicates"
- "Attribution gives credit to tune creators"
- "Integration with authentication from Task #9"
- "Ready for production backend integration"

## Troubleshooting Demo Issues

### Issue: "Sign in to access the community tune library"
**Solution**: Make sure you're logged in. Use demo account: test@esctuner.com / password123

### Issue: No tunes showing
**Solution**: 
- Check filters aren't too restrictive
- Tap filter icon → "Clear All Filters"
- Refresh the page

### Issue: Download fails
**Solution**: 
- This shouldn't happen with mock service
- Check you're logged in
- Try a different tune

### Issue: Tests fail
**Solution**:
- Make sure all files are in place (run verify_tune_library.sh)
- Check Swift version (should be 5.9+)
- Clean build folder: Product → Clean Build Folder

## Demo Script (For Presentations)

```
1. "Let me show you the Community Tune Library feature"
2. [Sign in with demo account]
3. "Once authenticated, users can access the tune library"
4. [Navigate to Tune Library]
5. "Here we have 5 community-shared tunes"
6. [Scroll through list]
7. "Each tune shows the vehicle type, motor KV, and who shared it"
8. [Tap filter icon]
9. "Users can filter by vehicle type, motor KV, and sort by popularity"
10. [Select 'Crawler' filter]
11. "Let's find a crawler tune"
12. [Select a tune]
13. "This shows all the parameters in the tune"
14. [Tap Download]
15. "Downloading adds it to your profile library"
16. [Show success message]
17. "The tune is now available to apply to your vehicles"
18. "This integrates with our authentication system from Task #9"
19. "And is ready for production backend integration"
```

## Next Steps After Demo

1. **Review the code**: Check TASK_11_SUMMARY.md for architecture details
2. **Run tests**: Verify all 29 tests pass
3. **Explore implementation**: Look at the service protocol and mock implementation
4. **Plan backend**: Review backend requirements in summary document
5. **Integration testing**: Test with real WiFi Linker hardware (when available)

## Success Criteria

✅ All files present and verified  
✅ 29 tests passing  
✅ Demo flow works without errors  
✅ Search and filter functionality works  
✅ Download tracking works  
✅ Attribution displays correctly  
✅ Integration with authentication works  

## Support

For issues or questions:
1. Check TASK_11_SUMMARY.md for detailed documentation
2. Run verify_tune_library.sh to check implementation
3. Review test file for usage examples
4. Check console for error messages

---

**Demo Account**: test@esctuner.com / password123  
**Verification Script**: ./verify_tune_library.sh  
**Test Command**: swift test --filter TuneLibrary