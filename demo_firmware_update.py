#!/usr/bin/env python3
"""
ESC Tuner - Task #13 Demo: Firmware Update Alerts
Demonstrates checking GitHub releases API for ESCape32 firmware updates
"""

import json
import urllib.request
import urllib.error
from datetime import datetime

def check_github_releases():
    """Check GitHub releases API for ESCape32 firmware updates"""
    url = "https://api.github.com/repos/neoxic/ESCape32/releases"
    
    print("=" * 60)
    print("ESC Tuner - Firmware Update Check Demo")
    print("=" * 60)
    print()
    print(f"Checking GitHub releases API: {url}")
    print()
    
    try:
        # Make request to GitHub API
        req = urllib.request.Request(url)
        req.add_header('Accept', 'application/vnd.github.v3+json')
        req.add_header('User-Agent', 'ESC-Tuner-Demo/1.0')
        
        with urllib.request.urlopen(req, timeout=10) as response:
            data = json.loads(response.read().decode())
            
            if not data:
                print("❌ No releases found")
                return
            
            # Get the latest release
            latest = data[0]
            
            print(f"✓ Successfully fetched {len(data)} releases")
            print()
            print("LATEST RELEASE INFORMATION:")
            print("-" * 60)
            print(f"Tag Name:     {latest.get('tag_name', 'N/A')}")
            print(f"Release Name: {latest.get('name', 'N/A')}")
            print(f"Published:    {latest.get('published_at', 'N/A')}")
            print(f"URL:          {latest.get('html_url', 'N/A')}")
            print()
            
            # Extract version number
            tag_name = latest.get('tag_name', '')
            import re
            match = re.search(r'(?:rel|v)(\d+)', tag_name, re.IGNORECASE)
            if match:
                version = match.group(1)
                print(f"Version Number: {version}")
            else:
                print("Version Number: Could not parse")
            print()
            
            # Show firmware assets (exclude bootloaders)
            assets = latest.get('assets', [])
            firmware_assets = [a for a in assets if '.bin' in a.get('name', '') and 'BOOT' not in a.get('name', '')]
            
            print(f"FIRMWARE FILES ({len(firmware_assets)}):")
            print("-" * 60)
            for asset in firmware_assets:
                print(f"  • {asset.get('name', 'Unknown')}")
                print(f"    Size: {asset.get('size', 0):,} bytes")
                print(f"    Downloads: {asset.get('download_count', 0)}")
                print()
            
            # Show release notes (truncated)
            body = latest.get('body', '')
            if body:
                print("RELEASE NOTES (first 300 chars):")
                print("-" * 60)
                print(body[:300] + ("..." if len(body) > 300 else ""))
                print()
            
            # Simulate update alert
            print("=" * 60)
            print("🔔 FIRMWARE UPDATE ALERT")
            print("=" * 60)
            print()
            print(f"New firmware version available: {latest.get('tag_name', 'Unknown')}")
            print()
            print("To update your ESC:")
            print("  1. Connect to the ESCape32-WiFi-Link network")
            print("  2. Open the WiFi Linker web interface")
            print("  3. Manually upload the firmware file")
            print()
            print("⚠️  IMPORTANT: This app does NOT auto-flash firmware")
            print("   for safety reasons. You must manually flash via WiFi Linker.")
            print()
            print("=" * 60)
            print("Demo complete!")
            print("=" * 60)
            
    except urllib.error.HTTPError as e:
        print(f"❌ HTTP Error: {e.code} - {e.reason}")
        print("This might be due to rate limiting or network issues.")
    except urllib.error.URLError as e:
        print(f"❌ Network Error: {e.reason}")
        print("Please check your internet connection.")
    except Exception as e:
        print(f"❌ Error: {str(e)}")
        import traceback
        traceback.print_exc()

def main():
    """Main demo function"""
    print()
    print("ESC Tuner - Task #13: Firmware Update Alerts")
    print(f"Demo executed at: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print()
    
    # Run the check
    check_github_releases()
    
    print()
    print("KEY FEATURES DEMONSTRATED:")
    print("  ✓ GitHub Releases API integration")
    print("  ✓ Firmware version parsing")
    print("  ✓ Asset filtering (excludes bootloaders)")
    print("  ✓ Update alert with release notes")
    print("  ✓ NO auto-flash (safety feature)")
    print()

if __name__ == "__main__":
    main()
