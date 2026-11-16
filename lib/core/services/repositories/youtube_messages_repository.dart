import 'dart:convert';
import 'package:dio/dio.dart';
import '../../constants/external_links.dart';
import '../api/dio_client.dart';
import '../storage/local_storage.dart';
import '../../models/message.dart';
import '../../models/series.dart';
import 'audio_index_service.dart';
import 'messages_repository.dart';

class YouTubeMessagesRepository implements MessagesRepository {
  final DioClient client;
  final String channelId;
  final LocalStorage? storage;
  late final AudioIndexService audioIndexService;
  List<Message> _cachedMessages = [];
  final Map<String, List<Message>> _cachedSeriesMessages = {};
  DateTime? _lastChannelFetchAt;
  bool _diskCacheHydrated = false;
  final Set<String> _upcomingVideoIds = {};
  final Set<String> _playableCheckedIds = {};
  static const Duration _channelCacheTtl = Duration(minutes: 5);

  static const String hofMixlrAudioStreamUrl = 'https://listen.mixlr.com/8ab52fbebd925e2c2e98f8aa6d66028b';
  static const String hofMixlrChannelUrl = 'https://hofchurchglobal.mixlr.com';

  /// Resolves the canonical YouTube playlist ID for [seriesId], if known.
  static String? playlistIdForSeries(String seriesId) {
    final mapped = seriesPlaylistIds[seriesId];
    if (mapped != null && mapped.isNotEmpty) return mapped;
    if (seriesId.startsWith('series_PL') && seriesId.length > 7) {
      return seriesId.substring(7);
    }
    return null;
  }

  /// Canonical YouTube playlist URL for [seriesId], falling back to the HOF channel.
  static String playlistUrlForSeries(String seriesId) {
    final playlistId = playlistIdForSeries(seriesId);
    if (playlistId != null && playlistId.isNotEmpty) {
      return 'https://www.youtube.com/playlist?list=$playlistId';
    }
    return ExternalLinks.youtube;
  }

  static const Map<String, String> seriesPlaylistIds = {
    'series_PLFbBUtUoNrNk': 'PLFbBUtUoNrNk',
    'series_PLdqEAf5FSWQw': 'PLdqEAf5FSWQw',
    'series_40_dot': 'PLdqEAf5FSWQw',
    'series_PLD27jVQtMiiQ': 'PLD27jVQtMiiQ',
    'series_PLRmQVT8wgqaM': 'PLRmQVT8wgqaM',
    'series_hcm_2026': 'PLRmQVT8wgqaM',
    'series_PLU76nzkmEhPg': 'PLU76nzkmEhPg',
    'series_home_training': 'PLU76nzkmEhPg',
    'series_PLHtpWO83Kn2P9DRJHkLrJkJonvMC2q6EK': 'PLHtpWO83Kn2P9DRJHkLrJkJonvMC2q6EK',
    'series_followers': 'PLHtpWO83Kn2P9DRJHkLrJkJonvMC2q6EK',
    'series_PLHtpWO83Kn2NVhFdjulHGUHDvdiXUT1Kc': 'PLHtpWO83Kn2NVhFdjulHGUHDvdiXUT1Kc',
    'series_ephesians': 'PLHtpWO83Kn2NVhFdjulHGUHDvdiXUT1Kc',
    'series_PLHtpWO83Kn2Nmef5l-At6YYQOY0ukVVVg': 'PLHtpWO83Kn2Nmef5l-At6YYQOY0ukVVVg',
    'series_spirit_things': 'PLHtpWO83Kn2Nmef5l-At6YYQOY0ukVVVg',
    'series_PLHtpWO83Kn2PWBe8tBK6ove7ayQr4K3i8': 'PLHtpWO83Kn2PWBe8tBK6ove7ayQr4K3i8',
    'series_word_fest_2026': 'PLHtpWO83Kn2PWBe8tBK6ove7ayQr4K3i8',
    'series_PLHtpWO83Kn2Of_hA94jHJz5EjlMXclzD9': 'PLHtpWO83Kn2Of_hA94jHJz5EjlMXclzD9',
    'series_grace_radiance': 'PLHtpWO83Kn2Of_hA94jHJz5EjlMXclzD9',
    'series_PLHtpWO83Kn2OXiQfe-B0HBNk7KYYCZah4': 'PLHtpWO83Kn2OXiQfe-B0HBNk7KYYCZah4',
    'series_righteousness': 'PLHtpWO83Kn2OXiQfe-B0HBNk7KYYCZah4',
    'series_PLHtpWO83Kn2OO0-M5QpF-2r6DKfip20U5': 'PLHtpWO83Kn2OO0-M5QpF-2r6DKfip20U5',
    'series_hcm_2025': 'PLHtpWO83Kn2OO0-M5QpF-2r6DKfip20U5',
    'series_PLHtpWO83Kn2P-q0Yrd11VvNuqA5GnDPnq': 'PLHtpWO83Kn2P-q0Yrd11VvNuqA5GnDPnq',
    'series_shepherd': 'PLHtpWO83Kn2P-q0Yrd11VvNuqA5GnDPnq',
    'series_PLHtpWO83Kn2MVaDSvj1MNu4B2xMjphZ12': 'PLHtpWO83Kn2MVaDSvj1MNu4B2xMjphZ12',
    'series_PLHtpWO83Kn2NweAn8YGQ2hqgyzcqEaH2p': 'PLHtpWO83Kn2NweAn8YGQ2hqgyzcqEaH2p',
    'series_PLHtpWO83Kn2PHeGa2QKcpgU-j9E55zuyG': 'PLHtpWO83Kn2PHeGa2QKcpgU-j9E55zuyG',
    'series_supernatural': 'PLHtpWO83Kn2PHeGa2QKcpgU-j9E55zuyG',
    'series_PLHtpWO83Kn2ONNm_BmLo9lUyWMZCKiAj5': 'PLHtpWO83Kn2ONNm_BmLo9lUyWMZCKiAj5',
    'series_PLHtpWO83Kn2O4TKBNMfYQRKvxLUYqrN5V': 'PLHtpWO83Kn2O4TKBNMfYQRKvxLUYqrN5V',
    'series_PLHtpWO83Kn2Pz-BkirRWHHxR2l-W038l_': 'PLHtpWO83Kn2Pz-BkirRWHHxR2l-W038l_',
    'series_PLHtpWO83Kn2PRrsMnQ2FqZ7wjdIgcR4UA': 'PLHtpWO83Kn2PRrsMnQ2FqZ7wjdIgcR4UA',
    'series_PLHtpWO83Kn2MZvYZtWRPLLMV4pXxSO_WE': 'PLHtpWO83Kn2MZvYZtWRPLLMV4pXxSO_WE',
    'series_PLHtpWO83Kn2OgFOH4Ub_kj8OcjE3U27es': 'PLHtpWO83Kn2OgFOH4Ub_kj8OcjE3U27es',
    'series_PLHtpWO83Kn2PVFaf_ZQ-ghnBEImTIgsk1': 'PLHtpWO83Kn2PVFaf_ZQ-ghnBEImTIgsk1',
    'series_PLHtpWO83Kn2NCEUNJivorV3qTe4chicGY': 'PLHtpWO83Kn2NCEUNJivorV3qTe4chicGY',
    'series_PLHtpWO83Kn2NiKV2v9MB3iXJQ4PpUdY-H': 'PLHtpWO83Kn2NiKV2v9MB3iXJQ4PpUdY-H',
    'series_PLHtpWO83Kn2PvAh3Dw-MTikH-PG0xZ5Hr': 'PLHtpWO83Kn2PvAh3Dw-MTikH-PG0xZ5Hr',
    'series_PLHtpWO83Kn2M6RIeoqkOltq1jT9rUM6Ee': 'PLHtpWO83Kn2M6RIeoqkOltq1jT9rUM6Ee',
    'series_PLHtpWO83Kn2MH6d-03Gn6j3xGnes0OT-0': 'PLHtpWO83Kn2MH6d-03Gn6j3xGnes0OT-0',
    'series_PLHtpWO83Kn2NMjSiyd4HEafQmZ-F8L1_c': 'PLHtpWO83Kn2NMjSiyd4HEafQmZ-F8L1_c',
    'series_PLHtpWO83Kn2PwsFJiHuyBjPxaIoepPH8p': 'PLHtpWO83Kn2PwsFJiHuyBjPxaIoepPH8p',
    'series_PLHtpWO83Kn2Pd7SsBxqL_eiavcvSWI6V2': 'PLHtpWO83Kn2Pd7SsBxqL_eiavcvSWI6V2',
    'series_PLHtpWO83Kn2OgFq7dvzLFwvDTUjrLwGA4': 'PLHtpWO83Kn2OgFq7dvzLFwvDTUjrLwGA4',
    'series_PLHtpWO83Kn2Me5nh6Wo5jlj5ueJ2VkMs5': 'PLHtpWO83Kn2Me5nh6Wo5jlj5ueJ2VkMs5',
    'series_PLHtpWO83Kn2NWGaZa-FHGlVknVmFvDzZo': 'PLHtpWO83Kn2NWGaZa-FHGlVknVmFvDzZo',
    'series_PLHtpWO83Kn2MfoQ5njsKkuenns-GIm1ND': 'PLHtpWO83Kn2MfoQ5njsKkuenns-GIm1ND',
    'series_PLHtpWO83Kn2OjABJnkjasL1tt5Dy2yfET': 'PLHtpWO83Kn2OjABJnkjasL1tt5Dy2yfET',
    'series_PLHtpWO83Kn2OMWc8O6RxrhUZJLXL2xyvO': 'PLHtpWO83Kn2OMWc8O6RxrhUZJLXL2xyvO',
    'series_PLHtpWO83Kn2OYKc4cjRATDyTpT9Zig6At': 'PLHtpWO83Kn2OYKc4cjRATDyTpT9Zig6At',
    'series_PLHtpWO83Kn2NSJNbSOTYIILkkcGdHyJXd': 'PLHtpWO83Kn2NSJNbSOTYIILkkcGdHyJXd',
    'series_PLHtpWO83Kn2NxSswGnJZxbBJ4WJvjfj3e': 'PLHtpWO83Kn2NxSswGnJZxbBJ4WJvjfj3e',
    'series_PLHtpWO83Kn2OoRTGHLP1JvVMsb4ldtcdy': 'PLHtpWO83Kn2OoRTGHLP1JvVMsb4ldtcdy',
    'series_PLHtpWO83Kn2MznhFUbDwbE0CVwJcoqmKT': 'PLHtpWO83Kn2MznhFUbDwbE0CVwJcoqmKT',
    'series_PLHtpWO83Kn2MQIMt7avoBRXI4A4rLJhrN': 'PLHtpWO83Kn2MQIMt7avoBRXI4A4rLJhrN',
    'series_PLHtpWO83Kn2ONMLoTTyhzP8LnR8LCtvjo': 'PLHtpWO83Kn2ONMLoTTyhzP8LnR8LCtvjo',
    'series_PLHtpWO83Kn2PoqM8s60jbijaPkAGK8znY': 'PLHtpWO83Kn2PoqM8s60jbijaPkAGK8znY',
    'series_PLHtpWO83Kn2NzetLJ4OyRldspsHhRqSXE': 'PLHtpWO83Kn2NzetLJ4OyRldspsHhRqSXE',
    'series_PLHtpWO83Kn2NMYs9cf_AuU_-5DKF2EnkO': 'PLHtpWO83Kn2NMYs9cf_AuU_-5DKF2EnkO',
    'series_PLHtpWO83Kn2MylUEGatzAR8J2wN3DmSvZ': 'PLHtpWO83Kn2MylUEGatzAR8J2wN3DmSvZ',
    'series_PLHtpWO83Kn2NdAwTQS0Zgk9fL7kOIcqIT': 'PLHtpWO83Kn2NdAwTQS0Zgk9fL7kOIcqIT',
    'series_PLHtpWO83Kn2N5tQPsqSkiUWLSma_xIQIW': 'PLHtpWO83Kn2N5tQPsqSkiUWLSma_xIQIW',
    'series_PLHtpWO83Kn2PJhPCYVZCWcPCSng7Mflcu': 'PLHtpWO83Kn2PJhPCYVZCWcPCSng7Mflcu',
    'series_PLHtpWO83Kn2OaNwoNwi_OcIXWJmNDXg8t': 'PLHtpWO83Kn2OaNwoNwi_OcIXWJmNDXg8t',
    'series_PLHtpWO83Kn2Mg1FIpYss0GwUynzanHCXV': 'PLHtpWO83Kn2Mg1FIpYss0GwUynzanHCXV',
    'series_PLHtpWO83Kn2MkrWtei-vwJPpBk4a3wxwR': 'PLHtpWO83Kn2MkrWtei-vwJPpBk4a3wxwR',
    'series_PLHtpWO83Kn2NDWiWcNZiWUPcTwtdXin-k': 'PLHtpWO83Kn2NDWiWcNZiWUPcTwtdXin-k',
  };

  static final List<Series> officialSeriesList = [
    const Series(
      id: 'series_PLdqEAf5FSWQw',
      title: '40 Days of Transformation (40 DOT)',
      description: 'An intensive journey in the Word, prayer, and spiritual renewal with Rev. Peter Alabi.',
      artworkUrl: 'https://i.ytimg.com/vi/1Jy5IFFSwqY/hqdefault.jpg',
      year: 2026,
      messageCount: 13,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NVhFdjulHGUHDvdiXUT1Kc',
      title: 'The Book of Ephesians',
      description: 'A comprehensive, revelatory study on the wealth, walk, and warfare of the believer in Christ with Rev. Peter Alabi.',
      artworkUrl: 'https://i.ytimg.com/vi/lb7etMct7PE/hqdefault.jpg',
      year: 2026,
      messageCount: 34,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLRmQVT8wgqaM',
      title: 'Heritage Camp Meeting 2026',
      description: 'Annual apostolic convocation for Heritage of Faith Church worldwide.',
      artworkUrl: 'https://i.ytimg.com/vi/VqCE9ouLniI/hqdefault.jpg',
      year: 2026,
      messageCount: 34,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2PWBe8tBK6ove7ayQr4K3i8',
      title: 'Word Festival 2026',
      description: 'Faith, divine leading, and consistency in the revelations of grace with Rev. Peter Alabi.',
      artworkUrl: 'https://i.ytimg.com/vi/QzcMR5-dAI4/hqdefault.jpg',
      year: 2026,
      messageCount: 8,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2Nmef5l-At6YYQOY0ukVVVg',
      title: 'The Things of the Spirit',
      description: 'Walking in the dynamic operational presence, gifts, and promptings of the Holy Spirit.',
      artworkUrl: 'https://i.ytimg.com/vi/QcgL6pfkO2I/hqdefault.jpg',
      year: 2026,
      messageCount: 11,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2P9DRJHkLrJkJonvMC2q6EK',
      title: 'Followers of Christ',
      description: 'True discipleship, spiritual fathering, and following the pattern of Christ.',
      artworkUrl: 'https://i.ytimg.com/vi/XMYKzv81WP0/hqdefault.jpg',
      year: 2026,
      messageCount: 12,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2Of_hA94jHJz5EjlMXclzD9',
      title: 'Grace and Radiance',
      description: 'Manifesting the glory, righteousness, and unmerited favor of God in every area of living.',
      artworkUrl: 'https://i.ytimg.com/vi/PDZl7MNtLZc/hqdefault.jpg',
      year: 2025,
      messageCount: 8,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OXiQfe-B0HBNk7KYYCZah4',
      title: 'Righteousness - The Gift of No-Condemnation',
      description: 'Standing blameless and unaccused before the Father through the finished work of Jesus Christ.',
      artworkUrl: 'https://i.ytimg.com/vi/UEAFC5LBdSw/hqdefault.jpg',
      year: 2025,
      messageCount: 8,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OO0-M5QpF-2r6DKfip20U5',
      title: 'Heritage Camp Meeting 2025',
      description: 'Annual apostolic convocation for Heritage of Faith Church worldwide.',
      artworkUrl: 'https://i.ytimg.com/vi/YakAY-kFkRs/hqdefault.jpg',
      year: 2025,
      messageCount: 32,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2P-q0Yrd11VvNuqA5GnDPnq',
      title: 'The Lord Our Shepherd',
      description: 'Resting in the unfailing provision, protection, and leadership of the Great Shepherd.',
      artworkUrl: 'https://i.ytimg.com/vi/rkBHHxayukA/hqdefault.jpg',
      year: 2025,
      messageCount: 20,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2MVaDSvj1MNu4B2xMjphZ12',
      title: 'Resurrection Faith Convention 2025',
      description: 'Celebrating the triumph and power of the resurrection of Jesus Christ.',
      artworkUrl: 'https://i.ytimg.com/vi/EGMnc1kMwKc/hqdefault.jpg',
      year: 2025,
      messageCount: 20,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NweAn8YGQ2hqgyzcqEaH2p',
      title: 'Ambidextrous Believers',
      description: 'Skilled in righteousness and proficient in every good work of the Kingdom.',
      artworkUrl: 'https://i.ytimg.com/vi/lYqiBlJxMD8/hqdefault.jpg',
      year: 2025,
      messageCount: 53,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2PHeGa2QKcpgU-j9E55zuyG',
      title: 'A Supernatural Life',
      description: 'Living conscious of divine life and the supernatural abilities of God.',
      artworkUrl: 'https://i.ytimg.com/vi/1YdflY-Gry4/hqdefault.jpg',
      year: 2025,
      messageCount: 40,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2ONNm_BmLo9lUyWMZCKiAj5',
      title: 'Family Weekend',
      description: 'Building godly homes, honoring God in marriage and parenting.',
      artworkUrl: 'https://i.ytimg.com/vi/XmcjdWGR3_Q/hqdefault.jpg',
      year: 2025,
      messageCount: 13,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2O4TKBNMfYQRKvxLUYqrN5V',
      title: 'The Gospel of Salvation',
      description: 'Apostolic foundational teaching on the power of God unto salvation.',
      artworkUrl: 'https://i.ytimg.com/vi/sM55-4OHlIg/hqdefault.jpg',
      year: 2025,
      messageCount: 16,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLU76nzkmEhPg',
      title: 'Spiritual Home Training Series - August 2026',
      description: 'Training and raising families grounded in righteousness and honor.',
      artworkUrl: 'https://i.ytimg.com/vi/kmqCJgUhUK8/hqdefault.jpg',
      year: 2026,
      messageCount: 16,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLFbBUtUoNrNk',
      title: 'Young Minister Training School (YMTS)',
      description: 'Equipping and mentoring ministers in doctrine, pastoral ethics, and spiritual excellence.',
      artworkUrl: 'https://i.ytimg.com/pl_c/PLFbBUtUoNrNk/studio_square_thumbnail.jpg',
      year: 2024,
      messageCount: 3,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2Pz-BkirRWHHxR2l-W038l_',
      title: 'How to Have a Great Year',
      description: 'Spiritual keys and practical wisdom for walking in dominion throughout the year.',
      artworkUrl: 'https://i.ytimg.com/vi/LDwBGfS5hx4/hqdefault.jpg',
      year: 2025,
      messageCount: 7,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2PRrsMnQ2FqZ7wjdIgcR4UA',
      title: 'Vision Sunday 2025',
      description: 'Unveiling the apostolic direction and mandate for the season.',
      artworkUrl: 'https://i.ytimg.com/vi/I8OtXItriJo/hqdefault.jpg',
      year: 2025,
      messageCount: 1,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2MZvYZtWRPLLMV4pXxSO_WE',
      title: 'The Prayer of a Righteous Man',
      description: 'Prevailing prayer that releases dynamic power in Christian life.',
      artworkUrl: 'https://i.ytimg.com/vi/-ifltwSQ_98/hqdefault.jpg',
      year: 2025,
      messageCount: 2,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OgFOH4Ub_kj8OcjE3U27es',
      title: 'Dealing With Unbelief',
      description: 'Overcoming doubts and establishing your heart firm in the faith of the Son of God.',
      artworkUrl: 'https://i.ytimg.com/vi/OWfB9GGu8yY/hqdefault.jpg',
      year: 2025,
      messageCount: 7,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2PVFaf_ZQ-ghnBEImTIgsk1',
      title: 'Word Festival 2025',
      description: 'Feasting on the unadulterated Word of God with signs and revelations following.',
      artworkUrl: 'https://i.ytimg.com/vi/oOMSJ3Tmu9w/hqdefault.jpg',
      year: 2025,
      messageCount: 10,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NCEUNJivorV3qTe4chicGY',
      title: 'Christmas Service',
      description: 'Celebrating the advent of our Lord Jesus and the grace of our salvation.',
      artworkUrl: 'https://i.ytimg.com/vi/sPIgImyD9Ds/hqdefault.jpg',
      year: 2025,
      messageCount: 9,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NiKV2v9MB3iXJQ4PpUdY-H',
      title: "Dad's Birthday",
      description: 'Honoring spiritual fatherhood and celebrating God’s grace in ministry.',
      artworkUrl: 'https://i.ytimg.com/vi/fDqJgu256KA/hqdefault.jpg',
      year: 2024,
      messageCount: 1,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2PvAh3Dw-MTikH-PG0xZ5Hr',
      title: 'Heritage Camp Meeting 2024',
      description: 'Historic convocation of grace, spiritual encounters, and apostolic impartation.',
      artworkUrl: 'https://i.ytimg.com/vi/rMQUcrPLlf8/hqdefault.jpg',
      year: 2024,
      messageCount: 13,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2M6RIeoqkOltq1jT9rUM6Ee',
      title: 'End of Year Admonitions 2024',
      description: 'Pastoral counsel and prophetic guidance to finish strong in the Lord.',
      artworkUrl: 'https://i.ytimg.com/vi/kNd13zwAh2Q/hqdefault.jpg',
      year: 2024,
      messageCount: 8,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2MH6d-03Gn6j3xGnes0OT-0',
      title: 'End of Year Prayers 2024',
      description: 'Standing in priestly intercession and declaring victory over the coming season.',
      artworkUrl: 'https://i.ytimg.com/vi/4MyWJSv_3fg/hqdefault.jpg',
      year: 2024,
      messageCount: 4,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NMjSiyd4HEafQmZ-F8L1_c',
      title: 'Supernatural Boldness',
      description: 'Walking fearless and steadfast in the power of the Holy Spirit.',
      artworkUrl: 'https://i.ytimg.com/vi/KiD9Zut6agI/hqdefault.jpg',
      year: 2024,
      messageCount: 16,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2PwsFJiHuyBjPxaIoepPH8p',
      title: 'Four Areas Your Faith Confessions Must Cover',
      description: 'Releasing the authority of the Word through systematic and scriptural confession.',
      artworkUrl: 'https://i.ytimg.com/vi/ixP0SjCtWd8/hqdefault.jpg',
      year: 2024,
      messageCount: 9,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2Pd7SsBxqL_eiavcvSWI6V2',
      title: 'Go Ye',
      description: 'The Great Commission, apostolic outreach, and world evangelization.',
      artworkUrl: 'https://i.ytimg.com/vi/mJSTVItWeb4/hqdefault.jpg',
      year: 2024,
      messageCount: 21,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OgFq7dvzLFwvDTUjrLwGA4',
      title: 'The Anointing',
      description: 'The purpose, function, and preservation of the sacred anointing.',
      artworkUrl: 'https://i.ytimg.com/vi/rlm5sxHrkhE/hqdefault.jpg',
      year: 2024,
      messageCount: 4,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2Me5nh6Wo5jlj5ueJ2VkMs5',
      title: 'Think On These Things',
      description: 'Guarding the mind and aligning your thought life with biblical reality.',
      artworkUrl: 'https://i.ytimg.com/vi/xXFSkcNCUY4/hqdefault.jpg',
      year: 2024,
      messageCount: 3,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NWGaZa-FHGlVknVmFvDzZo',
      title: 'The Counsel of God',
      description: 'Discovering and walking in the perfect will and predetermined purpose of God.',
      artworkUrl: 'https://i.ytimg.com/vi/V9IJjL5rKNI/hqdefault.jpg',
      year: 2024,
      messageCount: 12,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2MfoQ5njsKkuenns-GIm1ND',
      title: 'Fathers Day',
      description: 'Honoring spiritual and natural fathers in the body of Christ.',
      artworkUrl: 'https://i.ytimg.com/vi/3dcFGliUL5w/hqdefault.jpg',
      year: 2024,
      messageCount: 4,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OjABJnkjasL1tt5Dy2yfET',
      title: 'Divine Openings',
      description: 'Entering open doors and experiencing supernatural favor by the Spirit.',
      artworkUrl: 'https://i.ytimg.com/vi/adIFhAQNkxo/hqdefault.jpg',
      year: 2024,
      messageCount: 9,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OMWc8O6RxrhUZJLXL2xyvO',
      title: 'Apostolic Christianity',
      description: 'Returning to the apostolic foundations, purity of doctrine, and spiritual power.',
      artworkUrl: 'https://i.ytimg.com/vi/2neYhuQk75s/hqdefault.jpg',
      year: 2024,
      messageCount: 15,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OYKc4cjRATDyTpT9Zig6At',
      title: 'Super Sunday',
      description: 'Special celebration services with miracles, healings, and the glory of God.',
      artworkUrl: 'https://i.ytimg.com/vi/HEsrt_LQCnw/hqdefault.jpg',
      year: 2024,
      messageCount: 3,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NSJNbSOTYIILkkcGdHyJXd',
      title: 'Power of the Spirit',
      description: 'Operating in spiritual gifts and demonstrations of the Holy Ghost.',
      artworkUrl: 'https://i.ytimg.com/vi/l5PS13OP35s/hqdefault.jpg',
      year: 2023,
      messageCount: 11,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NxSswGnJZxbBJ4WJvjfj3e',
      title: 'Army of Disciples',
      description: 'Raising trained disciples who replicate the character and power of Christ.',
      artworkUrl: 'https://i.ytimg.com/vi/CBW2TXkPoxs/hqdefault.jpg',
      year: 2023,
      messageCount: 1,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OoRTGHLP1JvVMsb4ldtcdy',
      title: 'How to Be Led by the Holy Spirit',
      description: 'Hearing God with accuracy and walking by the inward witness of the Spirit.',
      artworkUrl: 'https://i.ytimg.com/vi/gwgR2j3rY98/hqdefault.jpg',
      year: 2023,
      messageCount: 10,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2MznhFUbDwbE0CVwJcoqmKT',
      title: 'Vision Sunday',
      description: 'Setting spiritual sights on the horizon of faith and divine direction.',
      artworkUrl: 'https://i.ytimg.com/vi/naT2W8M1t98/hqdefault.jpg',
      year: 2023,
      messageCount: 4,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2MQIMt7avoBRXI4A4rLJhrN',
      title: 'Parakletos: Knowing the Person and Ministry of the Holy Spirit',
      description: 'A deep, transformative study into our divine Helper, Advocate, and Comforter.',
      artworkUrl: 'https://i.ytimg.com/vi/hRXjcQ31LC4/hqdefault.jpg',
      year: 2023,
      messageCount: 24,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2ONMLoTTyhzP8LnR8LCtvjo',
      title: 'Stronger in Faith',
      description: 'Building unshakeable confidence in the faithfulness and integrity of God.',
      artworkUrl: 'https://i.ytimg.com/vi/CRGzGaoOj_o/hqdefault.jpg',
      year: 2023,
      messageCount: 14,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2PoqM8s60jbijaPkAGK8znY',
      title: 'New Creation Realities',
      description: 'Understanding your new life, righteousness, and divine nature in Christ Jesus.',
      artworkUrl: 'https://i.ytimg.com/vi/GKTO1g09GcM/hqdefault.jpg',
      year: 2023,
      messageCount: 9,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NzetLJ4OyRldspsHhRqSXE',
      title: 'Faith Boosters',
      description: 'Quickening your faith through the preaching of the incorruptible Word.',
      artworkUrl: 'https://i.ytimg.com/vi/b1LFKrJ7p5Q/hqdefault.jpg',
      year: 2023,
      messageCount: 7,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NMYs9cf_AuU_-5DKF2EnkO',
      title: 'Graces and Places',
      description: 'Locating your geographical and spiritual placement for maximum fruitfulness.',
      artworkUrl: 'https://i.ytimg.com/vi/-oUqOB1keGU/hqdefault.jpg',
      year: 2023,
      messageCount: 32,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2MylUEGatzAR8J2wN3DmSvZ',
      title: 'The Life of God',
      description: 'Partaking of Zoë — the indestructible, eternal life of God within you.',
      artworkUrl: 'https://i.ytimg.com/vi/CUCva-1pQdE/hqdefault.jpg',
      year: 2023,
      messageCount: 3,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NdAwTQS0Zgk9fL7kOIcqIT',
      title: 'Moving from Problems to Purpose',
      description: 'Translating life challenges into stepping stones for God’s eternal counsel.',
      artworkUrl: 'https://i.ytimg.com/vi/K7PK5aTumqI/hqdefault.jpg',
      year: 2023,
      messageCount: 10,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2N5tQPsqSkiUWLSma_xIQIW',
      title: 'Godly Relationships',
      description: 'Wisdom for courtship, marriage, friendships, and fellowship in Christ.',
      artworkUrl: 'https://i.ytimg.com/vi/Oq_hCVOpKag/hqdefault.jpg',
      year: 2023,
      messageCount: 17,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2PJhPCYVZCWcPCSng7Mflcu',
      title: 'Praying for Others',
      description: 'Priestly intercession, bearing burdens, and labouring fervently in prayer.',
      artworkUrl: 'https://i.ytimg.com/vi/eOMVCPFgDW8/hqdefault.jpg',
      year: 2023,
      messageCount: 4,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2OaNwoNwi_OcIXWJmNDXg8t',
      title: 'Inclined',
      description: 'Incline your ear to wisdom and apply your heart to spiritual understanding.',
      artworkUrl: 'https://i.ytimg.com/vi/7dg8u_ygACU/hqdefault.jpg',
      year: 2022,
      messageCount: 18,
      category: 'wednesday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2Mg1FIpYss0GwUynzanHCXV',
      title: 'End of the Year Admonitions 2022',
      description: 'Prophetic insights and spiritual preparation for the coming days.',
      artworkUrl: 'https://i.ytimg.com/vi/KDCjTPWxeIw/hqdefault.jpg',
      year: 2022,
      messageCount: 2,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2MkrWtei-vwJPpBk4a3wxwR',
      title: 'Our Heritage',
      description: 'Celebrating the legacy of righteousness, faith, and apostolic grace in HOF.',
      artworkUrl: 'https://i.ytimg.com/vi/krXHKsgIgzA/hqdefault.jpg',
      year: 2022,
      messageCount: 25,
      category: 'sunday',
    ),
    const Series(
      id: 'series_PLHtpWO83Kn2NDWiWcNZiWUPcTwtdXin-k',
      title: 'Spiritual Home Training Series 3: Honour to Whom It Is Due',
      description: 'Cultivating the spirit and culture of honor in home, church, and society.',
      artworkUrl: 'https://i.ytimg.com/vi/RH-SJnUUUgI/hqdefault.jpg',
      year: 2022,
      messageCount: 4,
      category: 'wednesday',
    ),
  ];

  static final Map<String, List<Map<String, String>>> authenticSeriesData = {
    'series_PLdqEAf5FSWQw': _fortyDotData,
    'series_40_dot': _fortyDotData,
    'series_PLHtpWO83Kn2NVhFdjulHGUHDvdiXUT1Kc': _ephesiansData,
    'series_ephesians': _ephesiansData,
    'series_PLHtpWO83Kn2Nmef5l-At6YYQOY0ukVVVg': _spiritThingsData,
    'series_spirit_things': _spiritThingsData,
    'series_PLHtpWO83Kn2PWBe8tBK6ove7ayQr4K3i8': _wordFest2026Data,
    'series_word_fest_2026': _wordFest2026Data,
    'series_PLHtpWO83Kn2Of_hA94jHJz5EjlMXclzD9': _graceRadianceData,
    'series_grace_radiance': _graceRadianceData,
    'series_PLHtpWO83Kn2OXiQfe-B0HBNk7KYYCZah4': _righteousnessData,
    'series_righteousness': _righteousnessData,
    'series_PLHtpWO83Kn2OO0-M5QpF-2r6DKfip20U5': _hcm2025Data,
    'series_hcm_2025': _hcm2025Data,
    'series_PLHtpWO83Kn2P-q0Yrd11VvNuqA5GnDPnq': _shepherdData,
    'series_shepherd': _shepherdData,
    'series_PLHtpWO83Kn2P9DRJHkLrJkJonvMC2q6EK': _followersData,
    'series_followers': _followersData,
  };

  static final List<Map<String, String>> _fortyDotData = [
    {'id': 'i-BVFWjV7dM', 'title': 'DAY 1 — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 8'},
    {'id': 'dtFPfy6M15g', 'title': 'DAY 2 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 6'},
    {'id': '_dMObG5A8Po', 'title': 'DAY 3 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': '2 Corinthians 5'},
    {'id': 'xT5uMAdMrnk', 'title': 'DAY 4 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Philippians 3'},
    {'id': 'gQVqZ2CHFeI', 'title': 'DAY 5 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 5'},
    {'id': 'Q-ykl_IuVIA', 'title': 'DAY 6 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 3'},
    {'id': 'FJ2HceoC0KY', 'title': 'DAY 7 — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Galatians 4'},
    {'id': '8vL3VwzF22Y', 'title': 'DAY 8 — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 8'},
    {'id': 'w28dI5qfmRE', 'title': 'DAY 9 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 2'},
    {'id': 'WTxMBL6xVRY', 'title': 'DAY 10 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Colossians 1'},
    {'id': '1Jy5IFFSwqY', 'title': 'DAY 11 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 1'},
    {'id': 'AfTKL4u7JzU', 'title': 'DAY 12 EVENING — 40 DOT', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 8'},
  ];

  static final List<Map<String, String>> _ephesiansData = [
    {'id': 'J-syqnTr-xI', 'title': 'The Book of Ephesians — Part 1', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 1:1–6'},
    {'id': '2q6a2P7xLF8', 'title': 'The Book of Ephesians — Part 2', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 1:7–14'},
    {'id': 'Qrt98irXXus', 'title': '9 things That GOD Has Done For Us — The Book of Ephesians — Part 3', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 1:15–23'},
    {'id': 'OLo2KAQFgP0', 'title': 'The Book of Ephesians — Part 4', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 2:1–10'},
    {'id': 'Y3qNCszkjaU', 'title': 'The Book of Ephesians — Part 5', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 2:11–22'},
    {'id': 'rn3h6PUaAkQ', 'title': 'The Book of Ephesians — Part 6', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 3:1–13'},
    {'id': 'ZVG_ayFm5Ew', 'title': 'The Book of Ephesians — Part 7', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 3:14–21'},
    {'id': '5TAcbChFwqk', 'title': 'The Book of Ephesians — Part 8', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 4:1–16'},
    {'id': 'XH1DA300S4I', 'title': 'The Book of Ephesians — Part 9', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'Ephesians 4:17–32'},
    {'id': 'biIttVguWhE', 'title': 'The Book of Ephesians — Part 10', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 5:1–14'},
    {'id': 'rRccBtbsTYI', 'title': 'The Book of Ephesians — Part 11', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'Ephesians 5:15–21'},
    {'id': 'EAEuQIuEc8o', 'title': 'The Book of Ephesians — Part 12', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 5:22–33'},
    {'id': 'aS3avHBBwhg', 'title': 'The Book of Ephesians — Part 13 (A Prophetic Service)', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 6:1–9'},
    {'id': 'ep4pCvPyHHw', 'title': 'The Book of Ephesians — Part 14', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 2:1–10'},
    {'id': '4cZ-wjqEfes', 'title': 'The Book of Ephesians — Part 15', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 2:11–22'},
    {'id': 'SQT6qfXgfcE', 'title': 'The Book of Ephesians — Part 16', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 3:1–13'},
    {'id': 'bcK5RTuiqTw', 'title': 'The Book of Ephesians — Part 17', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 3:14–21'},
    {'id': 'WG16xMRocIA', 'title': 'The Book of Ephesians — Part 18', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 4:1–16'},
    {'id': 'EQDhWf-U9wg', 'title': 'The Book of Ephesians — Part 19', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 4:17–32'},
    {'id': 'QMsSsbUW6ss', 'title': 'The Book of Ephesians — Part 20', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 5:1–20'},
    {'id': 'kGl2HBT6Uyw', 'title': 'The Book of Ephesians — Part 21', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 5:21–33'},
    {'id': '9gsC8QRkXJM', 'title': 'The Book of Ephesians — Part 22', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 6:1–9'},
    {'id': 'lb7etMct7PE', 'title': 'Study on the Book of Ephesians — Part 23', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 6:10–24'},
  ];

  static final List<Map<String, String>> _spiritThingsData = [
    {'id': 'QcgL6pfkO2I', 'title': 'The Lordship of the Word In The Things of The Spirit — Part 2', 'speaker': 'Rev. Peter Alabi', 'scripture': '1 Corinthians 12'},
    {'id': 'dx6_JIgRVnQ', 'title': 'The Lordship of the Word In The Things of The Spirit — Part 1', 'speaker': 'Rev. Peter Alabi', 'scripture': '1 Corinthians 14'},
  ];

  static final List<Map<String, String>> _wordFest2026Data = [
    {'id': 'QzcMR5-dAI4', 'title': 'Faith and Divine Leading — Part 6', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Hebrews 11'},
    {'id': 'RlHPqUsJIXc', 'title': 'CONSISTENCY — Holding On to What We Know to Be True — Part 2', 'speaker': 'Pastor Funlola Alabi', 'scripture': '2 Timothy 1'},
    {'id': 'dw5Q_0iEUxM', 'title': 'Setting The Right Pace and Keeping The Right Pace — Part 2', 'speaker': 'Rev. Peter Alabi', 'scripture': '1 Corinthians 9'},
    {'id': '-JCGih_OPVo', 'title': 'CONSISTENCY — Holding On to What We Know to Be True', 'speaker': 'Pastor Funlola Alabi', 'scripture': '2 Timothy 3'},
    {'id': 'DbTWDrYgLJc', 'title': 'Sensitive Matters of The Calling', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 11'},
    {'id': 'VHSULYcuff8', 'title': 'Word Festival Prophecies', 'speaker': 'Rev. Peter Alabi', 'scripture': '1 Timothy 1'},
  ];

  static final List<Map<String, String>> _graceRadianceData = [
    {'id': 'PDZl7MNtLZc', 'title': 'Don\'t Give Up Give Thanks', 'speaker': 'Rev. Peter Alabi', 'scripture': '1 Thessalonians 5'},
    {'id': 'aZqv2Y2u3SU', 'title': 'Grace and Radiance — Part 4', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 5'},
    {'id': 'i605MCKGkPA', 'title': 'Grace and Radiance — Part 1', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ephesians 1'},
    {'id': 'Ph67eMhA3NM', 'title': 'Grace and Radiance — Part 3', 'speaker': 'Rev. Peter Alabi', 'scripture': '2 Corinthians 8'},
    {'id': 'Puu2eSFvheA', 'title': 'Grace and Radiance — Part 2', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 5'},
  ];

  static final List<Map<String, String>> _righteousnessData = [
    {'id': 'UEAFC5LBdSw', 'title': 'Righteousness: The Gift of No-Condemnation — Part 4', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 8:1'},
    {'id': '2bLFsOijVCw', 'title': 'Righteousness: The Gift of No-Condemnation — Part 3', 'speaker': 'Rev. Peter Alabi', 'scripture': '2 Corinthians 5:21'},
    {'id': 'MgFq7xEc7GA', 'title': 'Righteousness: The Gift of No-Condemnation — Part 2', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Romans 5:17'},
    {'id': '4GXs8GdZ784', 'title': 'Righteousness: The Gift of No-Condemnation — Part 1', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'Romans 3:21–26'},
  ];

  static final List<Map<String, String>> _hcm2025Data = [
    {'id': 'YakAY-kFkRs', 'title': 'HCM 2025: Day 7 — Grand Finale', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Acts 20:32'},
    {'id': '7j_NWUHjsJY', 'title': 'HCM 2025: Day 7 — Thanksgiving Service', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'Psalm 100'},
    {'id': 'WAXzol4QYc0', 'title': 'HCM 2025: Day 6 — Believers School of Ministry', 'speaker': 'Rev. Peter Alabi', 'scripture': '2 Timothy 2'},
    {'id': '9TgXgSUQRt8', 'title': 'HCM 2025: Day 5 — Finance Convention 2025', 'speaker': 'Rev. Peter Alabi', 'scripture': '2 Corinthians 9'},
    {'id': 'zW786PfJMLo', 'title': 'HCM 2025: Day 4 — How to Make the Most of Meetings', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Hebrews 10:25'},
  ];

  static final List<Map<String, String>> _shepherdData = [
    {'id': 'rkBHHxayukA', 'title': 'The Knowledge of The LORD Our Shepherd — Part 5', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Psalm 23'},
    {'id': 'U19wxBF8JNw', 'title': 'The Knowledge of The LORD Our Shepherd — Part 4', 'speaker': 'Rev. Peter Alabi', 'scripture': 'John 10'},
    {'id': 'ctT1rbuM1Vo', 'title': 'The Knowledge of The LORD Our Shepherd — Part 3', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Psalm 23'},
    {'id': 'O0uQ4itGbYg', 'title': 'The LORD Our Shepherd — Part 2', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Ezekiel 34'},
    {'id': 'RJfgeBsYfLI', 'title': 'The LORD Our Shepherd — Part 1', 'speaker': 'Rev. Peter Alabi', 'scripture': 'Psalm 23:1'},
  ];

  static final List<Map<String, String>> _followersData = [
    {'id': 'XMYKzv81WP0', 'title': 'Benefits of Discipleship — Part 6', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'Matthew 28:19'},
    {'id': 'uAvtyyYTOqs', 'title': 'Followers of Christ — Part 5', 'speaker': 'Rev. Peter Alabi', 'scripture': '1 Corinthians 11:1'},
    {'id': 'cUCrGAtA_48', 'title': 'Facts About Discipleship — Part 2', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'Luke 9:23'},
    {'id': '1kFulLCC3Uc', 'title': 'Facts About Discipleship — Part 1', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'John 8:31'},
    {'id': 'WFmFATjNTwM', 'title': 'Who Is A Disciple — Part 2', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'Luke 14:26'},
    {'id': 'ZphBzpZOIdg', 'title': 'Who Is A Disciple — Part 1', 'speaker': 'Pastor Funlola Alabi', 'scripture': 'Matthew 10:24'},
  ];

  YouTubeMessagesRepository({
    DioClient? client,
    this.channelId = 'UCV2xi_w10k6ewdPVxDP6uCQ',
    this.storage,
    AudioIndexService? audioIndexService,
    String? audioIndexUrl,
  }) : client = client ?? DioClient() {
    this.audioIndexService = audioIndexService ??
        AudioIndexService(
          client: this.client,
          storage: storage,
          indexUrl: audioIndexUrl,
        );
  }

  String _responseAsText(dynamic raw) {
    if (raw == null) return '';
    if (raw is String) return raw;
    return raw.toString();
  }

  void _hydrateCachedMessagesIfNeeded() {
    if (_diskCacheHydrated) return;
    _diskCacheHydrated = true;
    final raw = storage?.getCachedMessagesJson();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final hydrated = decoded
            .whereType<Map>()
            .map((m) => Message.fromJson(Map<String, dynamic>.from(m)))
            .where((m) => m.id.isNotEmpty && m.title.isNotEmpty)
            .toList();
        if (hydrated.isNotEmpty && _cachedMessages.isEmpty) {
          _cachedMessages = hydrated;
        }
      }
    } catch (_) {}
  }

  void _persistCachedMessages(List<Message> messages) {
    if (storage == null || messages.isEmpty) return;
    try {
      storage!.setCachedMessagesJson(
        jsonEncode(messages.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Checks whether the newest YouTube RSS candidate videos are scheduled
  /// upcoming placeholders (`isUpcoming: true` / `LIVE_STREAM_OFFLINE`) so
  /// they don't displace the latest completed sermon before broadcast starts.
  Future<void> _detectUpcomingStreams(
    List<Message> candidates, {
    bool forceRecheck = false,
  }) async {
    final toCheck = candidates
        .where(
          (m) =>
              m.youtubeVideoId.isNotEmpty &&
              !m.hasDirectAudio &&
              (forceRecheck || !_playableCheckedIds.contains(m.youtubeVideoId)),
        )
        .take(3)
        .toList();
    if (toCheck.isEmpty) return;

    await Future.wait(
      toCheck.map((m) async {
        final vid = m.youtubeVideoId;
        try {
          final raw = await client.get(
            'https://www.youtube.com/watch?v=$vid',
            options: Options(
              responseType: ResponseType.plain,
              headers: {'Accept': '*/*'},
            ),
          );
          final body = _responseAsText(raw);
          _playableCheckedIds.add(vid);
          if (body.isEmpty) return;
          final isUpcoming = body.contains('"isUpcoming":true') ||
              body.contains('"status":"LIVE_STREAM_OFFLINE"');
          if (isUpcoming) {
            _upcomingVideoIds.add(vid);
          } else {
            _upcomingVideoIds.remove(vid);
          }
        } catch (_) {
          // Offline or timeout: keep assumed playable.
        }
      }),
    );
  }

  /// Refreshes channel RSS and audio manifest caches on pull-to-refresh.
  Future<List<Message>> refreshMessages() => _fetchMessages(forceRefresh: true);

  @override
  Future<Message> getLatestMessage() async {
    final messages = await getMessages();
    if (messages.isNotEmpty) {
      return messages.firstWhere(
        (m) => !_upcomingVideoIds.contains(m.youtubeVideoId),
        orElse: () => messages.first,
      );
    }
    await audioIndexService.ensureLoaded();
    return audioIndexService.applyToMessage(
      Message(
        id: 'yt_AfTKL4u7JzU',
        title: 'DAY 12 EVENING — 40 DOT',
        speaker: 'Rev. Peter Alabi',
        date: DateTime(2026, 11, 12),
        seriesId: 'series_40_dot',
        partNumber: 12,
        scriptureRef: 'Romans 8',
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 75),
        youtubeVideoId: 'AfTKL4u7JzU',
        audioUrl: '',
        standardAudioSizeBytes: 0,
        highAudioSizeBytes: 0,
        thumbnailUrl: 'https://i2.ytimg.com/vi/AfTKL4u7JzU/hqdefault.jpg',
        description:
            '40 Days of Transformation: intensive prayer and revelatory apostolic teaching with Rev. Peter Alabi.',
      ),
      preferManifestDate: true,
    );
  }

  @override
  Future<List<Series>> getRecentSeries() async => officialSeriesList.take(4).toList();

  @override
  Future<List<Series>> getAllSeries() async => officialSeriesList;

  @override
  Future<Series?> getSeriesById(String seriesId) async {
    try {
      final pid = seriesPlaylistIds[seriesId] ?? seriesId.replaceFirst('series_', '');
      return officialSeriesList.firstWhere(
        (s) =>
            s.id == seriesId ||
            s.id == 'series_$pid' ||
            seriesPlaylistIds[s.id] == pid ||
            s.id.replaceFirst('series_', '') == pid,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Message>> getMessagesForSeries(String seriesId) async {
    await audioIndexService.ensureLoaded();
    if (_cachedSeriesMessages.containsKey(seriesId)) {
      return audioIndexService.applyToMessages(_cachedSeriesMessages[seriesId]!);
    }

    final playlistId = seriesPlaylistIds[seriesId] ?? seriesId.replaceFirst('series_', '');
    if (playlistId.isNotEmpty) {
      // 1. Try parsing full live YouTube playlist page
      try {
        final rawData = await client.get(
          'https://www.youtube.com/playlist?list=$playlistId',
          options: Options(
            responseType: ResponseType.plain,
            headers: {
              'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
              'Accept-Language': 'en-US,en;q=0.9',
            },
          ),
        );
        final resStr = _responseAsText(rawData);
        if (resStr.isNotEmpty) {
          final chunks = resStr.split('"lockupViewModel":');
          final parsed = <Message>[];
          for (final c in chunks.skip(1)) {
            final vm = RegExp(r'"(?:contentId|videoId)":\s*"([a-zA-Z0-9_-]{11})"').firstMatch(c);
            if (vm == null) continue;
            final vid = vm.group(1)!;

            final tm = RegExp(r'"title":\s*\{\s*(?:"content"|"runs":\[\{"text"):\s*"([^"]+)"').firstMatch(c) ??
                RegExp(r'"accessibilityContext":\s*\{\s*"label":\s*"([^"]+)"').firstMatch(c);
            final rawTitle = tm?.group(1) ?? 'Message';
            final cleanTitle = _cleanTitle(rawTitle);

            final dm = RegExp(r'"thumbnailBadgeViewModel":\s*\{.*?"text":\s*"([0-9:]+)"').firstMatch(c);
            final durStr = dm?.group(1) ?? '1:00:00';

            final partMatch = RegExp(r'\b(?:Part|Day|Lesson|Session)\s*(\d+)\b', caseSensitive: false).firstMatch(cleanTitle);
            final parsedPart = partMatch != null ? int.parse(partMatch.group(1)!) : parsed.length + 1;

            parsed.add(Message(
              id: 'yt_$vid',
              title: cleanTitle,
              speaker: cleanTitle.toUpperCase().contains('FUNLOLA ALABI') ? 'Pastor Funlola Alabi' : 'Rev. Peter Alabi',
              date: DateTime.now().subtract(Duration(days: parsed.length * 7)),
              seriesId: seriesId,
              partNumber: parsedPart,
              scriptureRef: _extractScripture(cleanTitle),
              scriptureTranslation: 'NKJV',
              duration: _parseDurationString(durStr),
              youtubeVideoId: vid,
              audioUrl: '',
              standardAudioSizeBytes: 0,
              highAudioSizeBytes: 0,
              thumbnailUrl: 'https://i2.ytimg.com/vi/$vid/hqdefault.jpg',
              description: '$cleanTitle. Heritage of Faith Church Global broadcast with ${cleanTitle.toUpperCase().contains("FUNLOLA ALABI") ? "Pastor Funlola Alabi" : "Rev. Peter Alabi"}.',
            ));
          }

          if (parsed.isNotEmpty) {
            // Sort ascending by part number so Part 1 is ALWAYS first!
            parsed.sort((a, b) => a.partNumber.compareTo(b.partNumber));
            final hydratedSeries =
                audioIndexService.applyToMessages(parsed, preferManifestDate: true);
            _cachedSeriesMessages[seriesId] = hydratedSeries;
            return hydratedSeries;
          }
        }
      } catch (_) {}

      // 2. Try XML playlist feed fallback
      try {
        final rawXml = await client.get(
          'https://www.youtube.com/feeds/videos.xml?playlist_id=$playlistId',
          options: Options(
            responseType: ResponseType.plain,
            headers: {'Accept': '*/*'},
          ),
        );
        final xmlStr = _responseAsText(rawXml);
        if (xmlStr.isNotEmpty) {
          final messages = _parseYouTubeRss(xmlStr, defaultSeriesId: seriesId);
          if (messages.isNotEmpty) {
            _cachedSeriesMessages[seriesId] = messages;
            return audioIndexService.applyToMessages(messages);
          }
        }
      } catch (_) {}
    }

    final fallback = audioIndexService.applyToMessages(
      _getFallbackSeriesMessages(seriesId),
      preferManifestDate: true,
    );
    _cachedSeriesMessages[seriesId] = fallback;
    return fallback;
  }

  List<Message> _mergeCatalogWithFallback(List<Message> primary) {
    final merged = <Message>[];
    final seenKeys = <String>{};

    void addUnique(Message msg) {
      final key = msg.youtubeVideoId.isNotEmpty ? msg.youtubeVideoId : msg.id;
      if (seenKeys.add(key)) {
        merged.add(msg);
      }
    }

    final hydratedPrimary = audioIndexService.applyToMessages(primary);
    for (final m in hydratedPrimary) {
      addUnique(m);
    }
    final hydratedFallback = audioIndexService.applyToMessages(
      _getAllFallbackMessages(),
      preferManifestDate: true,
    );
    for (final m in hydratedFallback) {
      addUnique(m);
    }
    for (final m in audioIndexService.extraCatalogMessages(merged)) {
      addUnique(m);
    }

    final hydrated = audioIndexService.applyToMessages(merged);
    hydrated.sort((a, b) {
      final aUpcoming = _upcomingVideoIds.contains(a.youtubeVideoId);
      final bUpcoming = _upcomingVideoIds.contains(b.youtubeVideoId);
      if (aUpcoming != bUpcoming) {
        return aUpcoming ? 1 : -1;
      }
      final sameDay = a.date.year == b.date.year &&
          a.date.month == b.date.month &&
          a.date.day == b.date.day;
      if (sameDay && a.hasDirectAudio != b.hasDirectAudio) {
        return a.hasDirectAudio ? -1 : 1;
      }
      return b.date.compareTo(a.date);
    });
    return hydrated;
  }

  @override
  Future<List<Message>> getMessages({
    String? category,
    String? seriesId,
    int? year,
    String? speaker,
  }) =>
      _fetchMessages(
        category: category,
        seriesId: seriesId,
        year: year,
        speaker: speaker,
      );

  Future<List<Message>> _fetchMessages({
    String? category,
    String? seriesId,
    int? year,
    String? speaker,
    bool forceRefresh = false,
  }) async {
    if (seriesId != null && category == null && year == null && speaker == null) {
      return getMessagesForSeries(seriesId);
    }

    await audioIndexService.ensureLoaded(forceRefresh: forceRefresh);
    _hydrateCachedMessagesIfNeeded();

    final isStale = _lastChannelFetchAt == null ||
        DateTime.now().difference(_lastChannelFetchAt!) >= _channelCacheTtl;

    if (!forceRefresh && !isStale && _cachedMessages.isNotEmpty) {
      final merged = _mergeCatalogWithFallback(_cachedMessages);
      return _filter(merged, category, seriesId, year, speaker);
    }

    try {
      final rawXml = await client.get(
        'https://www.youtube.com/feeds/videos.xml?channel_id=$channelId',
        options: Options(
          responseType: ResponseType.plain,
          headers: {'Accept': '*/*'},
        ),
      );
      final xmlStr = _responseAsText(rawXml);
      if (xmlStr.isNotEmpty) {
        final messages = _parseYouTubeRss(xmlStr);
        if (messages.isNotEmpty) {
          final sortedRss = List<Message>.from(messages)
            ..sort((a, b) => b.date.compareTo(a.date));
          await _detectUpcomingStreams(sortedRss, forceRecheck: forceRefresh);
          _cachedMessages = sortedRss;
          _lastChannelFetchAt = DateTime.now();
          final cacheable = sortedRss
              .where((m) => !_upcomingVideoIds.contains(m.youtubeVideoId))
              .toList();
          _persistCachedMessages(cacheable.isNotEmpty ? cacheable : sortedRss);
          final merged = _mergeCatalogWithFallback(sortedRss);
          return _filter(merged, category, seriesId, year, speaker);
        }
      }
    } catch (_) {}

    final merged = _mergeCatalogWithFallback(_cachedMessages);
    return _filter(merged, category, seriesId, year, speaker);
  }

  DateTime _fallbackDateForSeriesItem(Series series, int index) {
    if (series.id == 'series_40_dot' || series.id == 'series_PLdqEAf5FSWQw') {
      return DateTime(2026, 11, 1).add(Duration(days: index));
    }
    return DateTime(series.year, 1, 1).add(Duration(days: index * 7));
  }

  List<Message> _getFallbackSeriesMessages(String seriesId) {
    final pid = seriesPlaylistIds[seriesId] ?? seriesId.replaceFirst('series_', '');
    final series = officialSeriesList.firstWhere(
      (s) =>
          s.id == seriesId ||
          s.id == 'series_$pid' ||
          seriesPlaylistIds[s.id] == pid ||
          s.id.replaceFirst('series_', '') == pid,
      orElse: () => Series(
        id: seriesId,
        title: 'Sermon Series',
        description: 'Heritage of Faith Church Global teaching series with Rev. Peter Alabi.',
        artworkUrl: 'https://images.unsplash.com/photo-1507692049790-de58290a4334?w=600&auto=format&fit=crop',
        year: DateTime.now().year,
        messageCount: 4,
        category: 'sunday',
      ),
    );

    List<Map<String, String>>? vids = authenticSeriesData[seriesId];
    if (vids == null) {
      if (authenticSeriesData.containsKey('series_$pid')) {
        vids = authenticSeriesData['series_$pid'];
      } else {
        for (final entry in seriesPlaylistIds.entries) {
          if (entry.value == pid && authenticSeriesData.containsKey(entry.key)) {
            vids = authenticSeriesData[entry.key];
            break;
          }
        }
      }
    }
    if (vids != null && vids.isNotEmpty) {
      final activeVids = vids;
      final list = List.generate(
        activeVids.length,
        (i) {
          final v = activeVids[i];
          final vidId = v['id']!;
          final title = v['title']!;
          final partMatch = RegExp(r'\b(?:Part|Day|Lesson|Session)\s*(\d+)\b', caseSensitive: false).firstMatch(title);
          final parsedPart = partMatch != null ? int.parse(partMatch.group(1)!) : i + 1;
          return Message(
            id: 'yt_$vidId',
            title: title,
            speaker: v['speaker'] ?? (title.toUpperCase().contains('FUNLOLA ALABI') ? 'Pastor Funlola Alabi' : 'Rev. Peter Alabi'),
            date: _fallbackDateForSeriesItem(series, i),
            seriesId: seriesId,
            partNumber: parsedPart,
            scriptureRef: v['scripture'] ?? _extractScripture(title),
            scriptureTranslation: 'NKJV',
            duration: const Duration(minutes: 60),
            youtubeVideoId: vidId,
            audioUrl: '',
            standardAudioSizeBytes: 0,
            highAudioSizeBytes: 0,
            thumbnailUrl: 'https://i2.ytimg.com/vi/$vidId/hqdefault.jpg',
            description: '$title with ${v['speaker'] ?? "Rev. Peter Alabi"}. Heritage of Faith Church Global broadcast.',
          );
        },
      );
      list.sort((a, b) => a.partNumber.compareTo(b.partNumber));
      return list;
    }

    final count = series.messageCount > 0 ? series.messageCount : 4;
    return List.generate(
      count,
      (i) => Message(
        id: '${series.id}_part_${i + 1}',
        title: '${series.title} — Part ${i + 1}',
        speaker: 'Rev. Peter Alabi',
        date: _fallbackDateForSeriesItem(series, i),
        seriesId: series.id,
        partNumber: i + 1,
        scriptureRef: _extractScripture(series.title),
        scriptureTranslation: 'NKJV',
        duration: const Duration(minutes: 60),
        youtubeVideoId: '1Jy5IFFSwqY',
        audioUrl: '',
        standardAudioSizeBytes: 0,
        highAudioSizeBytes: 0,
        thumbnailUrl: series.artworkUrl.isNotEmpty
            ? series.artworkUrl
            : 'https://images.unsplash.com/photo-1507692049790-de58290a4334?w=600&auto=format&fit=crop',
        description: series.description,
      ),
    );
  }

  static final RegExp _scriptureRegex = RegExp(
    r'\b(?:Genesis|Exodus|Leviticus|Numbers|Deuteronomy|Joshua|Judges|Ruth|1\s*Samuel|2\s*Samuel|1\s*Kings|2\s*Kings|1\s*Chronicles|2\s*Chronicles|Ezra|Nehemiah|Esther|Job|Psalms?|Proverbs|Ecclesiastes|Song of Solomon|Isaiah|Jeremiah|Lamentations|Ezekiel|Daniel|Hosea|Joel|Amos|Obadiah|Jonah|Micah|Nahum|Habakkuk|Zephaniah|Haggai|Zechariah|Malachi|Matthew|Mark|Luke|John|Acts|Romans|1\s*Corinthians|2\s*Corinthians|Galatians|Ephesians|Philippians|Colossians|1\s*Thessalonians|2\s*Thessalonians|1\s*Timothy|2\s*Timothy|Titus|Philemon|Hebrews|James|1\s*Peter|2\s*Peter|1\s*John|2\s*John|3\s*John|Jude|Revelation)\s+\d+(?::\d+(?:[–-]\d+)?)?',
    caseSensitive: false,
  );

  String _extractScripture(String text) {
    final m = _scriptureRegex.firstMatch(text);
    return m != null ? m.group(0)! : '';
  }

  Duration _parseDurationString(String s) {
    try {
      final parts = s.split(':').map((p) => int.tryParse(p) ?? 0).toList();
      if (parts.length == 3) {
        return Duration(hours: parts[0], minutes: parts[1], seconds: parts[2]);
      } else if (parts.length == 2) {
        return Duration(minutes: parts[0], seconds: parts[1]);
      }
    } catch (_) {}
    return const Duration(minutes: 60);
  }

  List<Message> _getAllFallbackMessages() {
    return [
      ..._getFallbackSeriesMessages('series_40_dot'),
      ..._getFallbackSeriesMessages('series_ephesians'),
      ..._getFallbackSeriesMessages('series_spirit_things'),
      ..._getFallbackSeriesMessages('series_word_fest_2026'),
      ..._getFallbackSeriesMessages('series_grace_radiance'),
      ..._getFallbackSeriesMessages('series_righteousness'),
      ..._getFallbackSeriesMessages('series_shepherd'),
      ..._getFallbackSeriesMessages('series_followers'),
    ];
  }

  @override
  Future<List<Message>> searchMessages(String query) async {
    final all = await getMessages();
    final q = query.toLowerCase().trim();
    return all.where((m) => m.title.toLowerCase().contains(q) || m.speaker.toLowerCase().contains(q)).toList();
  }

  List<Message> _parseYouTubeRss(String xml, {String? defaultSeriesId}) {
    final List<Message> results = [];
    final entryRegex = RegExp(r'<entry>([\s\S]*?)<\/entry>');
    final matches = entryRegex.allMatches(xml);

    int part = 1;
    for (final match in matches) {
      final entry = match.group(1);
      if (entry == null) continue;

      final idMatch = RegExp(r'<yt:videoId>(.*?)<\/yt:videoId>').firstMatch(entry);
      final titleMatch = RegExp(r'<title>(.*?)<\/title>').firstMatch(entry);
      final publishedMatch = RegExp(r'<published>(.*?)<\/published>').firstMatch(entry);
      final descMatch = RegExp(r'<media:description>([\s\S]*?)<\/media:description>').firstMatch(entry);
      final thumbMatch = RegExp(r'<media:thumbnail url="(.*?)"').firstMatch(entry);

      if (idMatch != null && titleMatch != null) {
        final videoId = idMatch.group(1) ?? '';
        final rawTitle = titleMatch.group(1) ?? '';
        final cleanTitle = _cleanTitle(rawTitle);
        final publishedStr = publishedMatch?.group(1);
        final date = publishedStr != null ? DateTime.tryParse(publishedStr) ?? DateTime.now() : DateTime.now();
        final thumb = thumbMatch?.group(1) ?? 'https://i2.ytimg.com/vi/$videoId/hqdefault.jpg';
        final desc = descMatch?.group(1) ?? 'Heritage of Faith Church Global broadcast.';

        String determinedSeriesId = defaultSeriesId ?? 'series_40_dot';
        if (defaultSeriesId == null) {
          if (rawTitle.toUpperCase().contains('EPHESIANS')) {
            determinedSeriesId = 'series_ephesians';
          } else if (rawTitle.toUpperCase().contains('SPIRIT')) {
            determinedSeriesId = 'series_spirit_things';
          } else if (rawTitle.toUpperCase().contains('CAMP MEETING') || rawTitle.toUpperCase().contains('HCM')) {
            determinedSeriesId = 'series_hcm_2025';
          } else if (rawTitle.toUpperCase().contains('WORD FESTIVAL')) {
            determinedSeriesId = 'series_word_fest_2026';
          }
        }

        String speaker = 'Rev. Peter Alabi';
        if (rawTitle.toUpperCase().contains('FUNLOLA ALABI')) {
          speaker = 'Pastor Funlola Alabi';
        }

        final partMatch = RegExp(r'\b(?:Part|Day|Lesson|Session)\s*(\d+)\b', caseSensitive: false).firstMatch(cleanTitle);
        final parsedPart = partMatch != null ? int.parse(partMatch.group(1)!) : part++;

        results.add(
          Message(
            id: 'yt_$videoId',
            title: cleanTitle,
            speaker: speaker,
            date: date,
            seriesId: determinedSeriesId,
            partNumber: parsedPart,
            scriptureRef: _extractScripture(cleanTitle),
            scriptureTranslation: 'NKJV',
            duration: const Duration(minutes: 60),
            youtubeVideoId: videoId,
            audioUrl: '',
            standardAudioSizeBytes: 0,
            highAudioSizeBytes: 0,
            thumbnailUrl: thumb,
            description: desc.length > 250 ? '${desc.substring(0, 250)}...' : desc,
          ),
        );
      }
    }
    if (defaultSeriesId != null && results.isNotEmpty) {
      results.sort((a, b) => a.partNumber.compareTo(b.partNumber));
    }
    return results;
  }

  String _cleanTitle(String raw) {
    return raw
        .replaceAll('HOFCHURCHGLOBAL | ', '')
        .replaceAll('HOFCHURCHGLOBAL |', '')
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#39;', "'")
        .trim();
  }

  List<Message> _filter(List<Message> list, String? category, String? seriesId, int? year, String? speaker) {
    return list.where((m) {
      if (seriesId != null && m.seriesId != seriesId) return false;
      if (year != null && m.date.year != year) return false;
      if (speaker != null && !m.speaker.toLowerCase().contains(speaker.toLowerCase())) return false;
      return true;
    }).toList();
  }
}
