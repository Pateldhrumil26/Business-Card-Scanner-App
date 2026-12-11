import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Centralized global icon registry for the entire ScanX application.
///
/// Always import and reference `AppIcons.<name>` instead of mixing
/// Material `Icons` or scattered `LucideIcons` across screens.
class AppIcons {
  AppIcons._();

  // Bottom Navigation & Core Tabs
  static const IconData home = LucideIcons.house;
  static const IconData expos = LucideIcons.calendar;
  static const IconData scan = LucideIcons.scanLine;
  static const IconData contacts = LucideIcons.idCard;
  static const IconData contactRound = LucideIcons.contactRound;
  static const IconData profile = LucideIcons.userRound;
  static const IconData docs = LucideIcons.fileText;
  static const IconData qrCode = LucideIcons.qrCode;

  // Common Header & Toolbar Actions
  static const IconData search = LucideIcons.search;
  static const IconData refresh = LucideIcons.refreshCw;
  static const IconData back = LucideIcons.arrowLeft;
  static const IconData next = LucideIcons.chevronRight;
  static const IconData down = LucideIcons.chevronDown;
  static const IconData close = LucideIcons.x;
  static const IconData filter = LucideIcons.slidersHorizontal;
  static const IconData sort = LucideIcons.arrowUpDown;
  static const IconData more = LucideIcons.ellipsisVertical;

  // CRUD & Data Actions
  static const IconData add = LucideIcons.plus;
  static const IconData edit = LucideIcons.pencil;
  static const IconData delete = LucideIcons.trash2;
  static const IconData copy = LucideIcons.copy;
  static const IconData share = LucideIcons.share2;
  static const IconData download = LucideIcons.download;
  static const IconData upload = LucideIcons.upload;
  static const IconData view = LucideIcons.eye;
  static const IconData hide = LucideIcons.eyeOff;
  static const IconData settings = LucideIcons.settings2;
  static const IconData check = LucideIcons.check;

  // Communication & Links
  static const IconData phone = LucideIcons.phone;
  static const IconData email = LucideIcons.mail;
  static const IconData website = LucideIcons.globe;
  static const IconData mapPin = LucideIcons.mapPin;
  static const IconData map = LucideIcons.map;
  static const IconData externalLink = LucideIcons.externalLink;

  // Folders, Scanner & AI
  static const IconData folder = LucideIcons.folder;
  static const IconData folderPlus = LucideIcons.folderPlus;
  static const IconData folderOpen = LucideIcons.folderOpen;
  static const IconData camera = LucideIcons.camera;
  static const IconData gallery = LucideIcons.image;
  static const IconData layers = LucideIcons.layers;
  static const IconData crop = LucideIcons.crop;
  static const IconData rotate = LucideIcons.rotateCw;
  static const IconData sparkles = LucideIcons.sparkles;
  static const IconData qrScan = LucideIcons.scan;
  static const IconData tag = LucideIcons.tag;
  static const IconData notes = LucideIcons.stickyNote;

  // Expo, Account, Admin & Status
  static const IconData calendar = LucideIcons.calendar;
  static const IconData calendarPlus = LucideIcons.calendarPlus;
  static const IconData bookmark = LucideIcons.bookmark;
  static const IconData bell = LucideIcons.bell;
  static const IconData building = LucideIcons.building2;
  static const IconData users = LucideIcons.users;
  static const IconData user = LucideIcons.user;
  static const IconData shieldCheck = LucideIcons.shieldCheck;
  static const IconData lock = LucideIcons.lock;
  static const IconData logout = LucideIcons.logOut;
  static const IconData crown = LucideIcons.crown;
  static const IconData creditCard = LucideIcons.creditCard;
  static const IconData checkCircle = LucideIcons.circleCheck;
  static const IconData alertCircle = LucideIcons.circleAlert;
  static const IconData info = LucideIcons.info;
  static const IconData dashboard = LucideIcons.layoutDashboard;
  static const IconData briefcase = LucideIcons.briefcase;
}
