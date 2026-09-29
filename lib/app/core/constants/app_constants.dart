import 'package:flutter/material.dart';

enum SidebarTab {
  sessions,
  progress,
  profile,
  settings;

  String get label {
    switch (this) {
      case SidebarTab.sessions:
        return 'Sessions';
      case SidebarTab.progress:
        return 'Progress';
      case SidebarTab.profile:
        return 'Profile';
      case SidebarTab.settings:
        return 'Settings';
    }
  }

  IconData get icon {
    switch (this) {
      case SidebarTab.sessions:
        return Icons.people_alt_rounded;
      case SidebarTab.progress:
        return Icons.auto_awesome_rounded;
      case SidebarTab.profile:
        return Icons.person_rounded;
      case SidebarTab.settings:
        return Icons.settings_rounded;
    }
  }

  IconData get outlinedIcon {
    switch (this) {
      case SidebarTab.sessions:
        return Icons.people_outline_rounded;
      case SidebarTab.progress:
        return Icons.auto_awesome_outlined;
      case SidebarTab.profile:
        return Icons.person_outline_rounded;
      case SidebarTab.settings:
        return Icons.settings_outlined;
    }
  }

  String get screenText {
    switch (this) {
      case SidebarTab.sessions:
        return 'This is Session screen';
      case SidebarTab.progress:
        return 'This is Progress screen';
      case SidebarTab.profile:
        return 'This is Profile screen';
      case SidebarTab.settings:
        return 'This is Settings screen';
    }
  }
}

class AppConstants {
  AppConstants._();

  static const String appName = 'DuTalk';
  static const String appTagline = 'AI Language Companion';
  static const double minDesktopWidth = 800.0;
  static const double minDesktopHeight = 600.0;
}
