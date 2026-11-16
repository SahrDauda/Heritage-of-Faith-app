import 'package:flutter/material.dart';

enum AudioQualityPreference {
  saveData,
  bestQuality,
}

class AppSettings {
  final ThemeMode themeMode;
  final bool dataSaverEnabled;
  final bool downloadWifiOnly;
  final AudioQualityPreference listeningQuality;
  final bool notifyNewMessages;
  final bool notifyLiveServices;
  final bool notifyCampMeeting;
  final bool notifyBlogPosts;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.dataSaverEnabled = false,
    this.downloadWifiOnly = true,
    this.listeningQuality = AudioQualityPreference.saveData,
    this.notifyNewMessages = true,
    this.notifyLiveServices = true,
    this.notifyCampMeeting = true,
    this.notifyBlogPosts = false,
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    bool? dataSaverEnabled,
    bool? downloadWifiOnly,
    AudioQualityPreference? listeningQuality,
    bool? notifyNewMessages,
    bool? notifyLiveServices,
    bool? notifyCampMeeting,
    bool? notifyBlogPosts,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      dataSaverEnabled: dataSaverEnabled ?? this.dataSaverEnabled,
      downloadWifiOnly: downloadWifiOnly ?? this.downloadWifiOnly,
      listeningQuality: listeningQuality ?? this.listeningQuality,
      notifyNewMessages: notifyNewMessages ?? this.notifyNewMessages,
      notifyLiveServices: notifyLiveServices ?? this.notifyLiveServices,
      notifyCampMeeting: notifyCampMeeting ?? this.notifyCampMeeting,
      notifyBlogPosts: notifyBlogPosts ?? this.notifyBlogPosts,
    );
  }
}

