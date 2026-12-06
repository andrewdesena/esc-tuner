#!/usr/bin/env python3
"""
ESC Tuner - Profile Management Demo (Simplified)
Task #7: Profile Management UI

This script demonstrates the profile management workflow without requiring
external WebSocket dependencies. It simulates the ESC communication.
"""

import json
from typing import Dict, List

class MockESClient:
    """Mock ESC client for demo purposes"""
    
    def __init__(self):
        self.parameters = {
            "arm": "0",
            "throt_set": "0",
            "throt_mode": "0",
            "timing": "15",
            "damp": "0",
            "revdir": "0"
        }
        self.connected = False
    
    def connect(self):
        """Simulate connection"""
        self.connected = True
        print("✓ Connected to ESC (simulated)")
    
    def set_parameter(self, name: str, value: str):
        """Set parameter value"""
        self.parameters[name] = value
        print(f"  set {name} {value}")
    
    def save_configuration(self):
        """Save configuration"""
        print("  save")
    
    def get_all_parameters(self) -> Dict[str, str]:
        """Get all parameters"""
        return self.parameters.copy()


class Profile:
    """Profile data model"""
    
    def __init__(self, name: str, description: str = "", parameters: Dict[str, str] = None):
        self.name = name
        self.description = description
        self.parameters = parameters or {}
    
    def to_dict(self) -> Dict:
        return {
            "name": self.name,
            "description": self.description,
            "parameters": self.parameters
        }


class Vehicle:
    """Vehicle data model"""
    
    def __init__(self, name: str, vehicle_type: str, make: str = "", model: str = ""):
        self.name = name
        self.vehicle_type = vehicle_type
        self.make = make
        self.model = model
        self.profiles: List[Profile] = []
        self.active_profile: Profile = None
    
    def add_profile(self, profile: Profile):
        """Add profile to vehicle"""
        self.profiles.append(profile)
    
    def switch_profile(self, profile_name: str, client: MockESClient) -> bool:
        """Switch to a profile by name and apply parameters"""
        for profile in self.profiles:
            if profile.name == profile_name:
                self.active_profile = profile
                
                # Apply parameters to ESC
                print(f"\nApplying parameters for '{profile.name}':")
                for param_name, param_value in profile.parameters.items():
                    client.set_parameter(param_name, param_value)
                
                # Save configuration
                client.save_configuration()
                print("✓ Parameters applied and saved")
                return True
        return False
    
    def to_dict(self) -> Dict:
        return {
            "name": self.name,
            "vehicle_type": self.vehicle_type,
            "make": self.make,
            "model": self.model,
            "profiles": [p.to_dict() for p in self.profiles],
            "active_profile": self.active_profile.name if self.active_profile else None
        }


def demo_profile_management():
    """Demo the profile management workflow"""
    
    print("=" * 60)
    print("ESC Tuner - Profile Management Demo")
    print("=" * 60)
    print()
    
    # Step 1: Connect to ESC
    print("Step 1: Connecting to ESC...")
    client = MockESClient()
    client.connect()
    print()
    
    # Step 2: Create vehicles
    print("Step 2: Creating vehicles...")
    vehicle1 = Vehicle("Traxxas Slash", "Basher", "Traxxas", "Slash")
    vehicle2 = Vehicle("Axial SCX10", "Crawler", "Axial", "SCX10")
    
    print(f"✓ Created vehicle: {vehicle1.name}")
    print(f"✓ Created vehicle: {vehicle2.name}")
    print()
    
    # Step 3: Create profiles for vehicle1
    print("Step 3: Creating profiles for", vehicle1.name)
    print()
    
    profile1 = Profile(
        name="Bash Tune",
        description="High power bash tune for aggressive driving",
        parameters={
            "throt_mode": "3",
            "timing": "25",
            "arm": "1"
        }
    )
    
    profile2 = Profile(
        name="Conservative Tune",
        description="Safe tuning for new battery and motor",
        parameters={
            "throt_mode": "1",
            "timing": "15",
            "arm": "0"
        }
    )
    
    profile3 = Profile(
        name="Drag Race",
        description="Optimized for drag racing",
        parameters={
            "throt_mode": "5",
            "timing": "30",
            "arm": "1"
        }
    )
    
    vehicle1.add_profile(profile1)
    vehicle1.add_profile(profile2)
    vehicle1.add_profile(profile3)
    
    print(f"✓ Created profile: {profile1.name}")
    print(f"✓ Created profile: {profile2.name}")
    print(f"✓ Created profile: {profile3.name}")
    print()
    
    # Step 4: Switch between profiles
    print("Step 4: Switching between profiles...")
    print()
    
    # Switch to profile 1
    print("=" * 60)
    print(f"Switching to: {profile1.name}")
    print(f"Description: {profile1.description}")
    print("=" * 60)
    vehicle1.switch_profile(profile1.name, client)
    print()
    
    # Switch to profile 2
    print("=" * 60)
    print(f"Switching to: {profile2.name}")
    print(f"Description: {profile2.description}")
    print("=" * 60)
    vehicle1.switch_profile(profile2.name, client)
    print()
    
    # Switch to profile 3
    print("=" * 60)
    print(f"Switching to: {profile3.name}")
    print(f"Description: {profile3.description}")
    print("=" * 60)
    vehicle1.switch_profile(profile3.name, client)
    print()
    
    # Step 5: Show final state
    print("=" * 60)
    print("Step 5: Final vehicle state:")
    print("=" * 60)
    print(json.dumps(vehicle1.to_dict(), indent=2))
    print()
    
    print("=" * 60)
    print("Demo Complete!")
    print("=" * 60)
    print()
    print("Summary:")
    print(f"  ✓ Created 2 vehicles")
    print(f"  ✓ Added {len(vehicle1.profiles)} profiles to '{vehicle1.name}'")
    print(f"  ✓ Switched between all profiles")
    print(f"  ✓ Each switch updated ESC parameters")
    print()
    print("In the real app:")
    print("  • iOS: Use ProfileManagementView in SwiftUI")
    print("  • Android: Use ProfileManagementScreen in Compose")
    print("  • Both use WebSocket to communicate with ESC")
    print()


if __name__ == "__main__":
    demo_profile_management()