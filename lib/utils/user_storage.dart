import 'dart:io';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:logging/logging.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/utils/logger.dart';
import 'package:memex/utils/secret_storage.dart';
import 'package:memex/domain/models/llm_config.dart';
import 'package:memex/domain/models/model_catalog.dart';
import 'package:memex/domain/models/agent_config.dart';
import 'package:memex/domain/models/location_context_config.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/domain/models/active_assistant_settings.dart';
import 'package:memex/domain/models/card_task_state.dart';
import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:memex/domain/models/agent_definitions.dart';
import 'package:memex/l10n/supported_languages.dart';
import '../l10n/app_localizations_ext.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/openai_auth_service.dart';
import 'package:memex/data/services/gemini_auth_service.dart';
import 'package:memex/data/services/claude_auth_service.dart';
import 'package:memex/domain/models/task_exceptions.dart';
import 'package:memex/llm_client/codex_responses_client.dart';
import 'package:memex/llm_client/gemini_oauth_client.dart';
import 'package:memex/llm_client/fallback_llm_client.dart';
import 'package:memex/data/services/avatar_media_service.dart';

/// Storage location for a user's workspace.
/// Like Obsidian: app storage (default), custom device folder, or iCloud (iOS).
/// Only affects this user's workspace; logs and DB stay in app storage.
enum StorageLocation {
  /// Default: app documents directory. Workspace may be removed on uninstall.
  app,

  /// User-chosen folder on device. Workspace persists across reinstall if path is still valid.
  custom,

  /// iCloud container (iOS only). Workspace syncs across devices; persists across reinstall.
  icloud,
}

/// User storage: userId persistence and per-user workspace storage preference.
class UserStorage {
  static AppLocalizationsExt? _l10n;
  static const String _keyUserId = 'user_id';
  static const String _keyPhotoSuggestionCache = 'photo_suggestion_cache';
  static const String _keyUserAvatar = 'user_avatar';
  static const String _keyLocationContextConfig = 'location_context_config';
  static const String _keyGeocodingCache = 'geocoding_cache';
  static const String _keyLatestSuperAgentHomeSessionIdPrefix =
      'latest_super_agent_home_session_id_';
  static const String _keyMemexAgentNotificationPermissionPromptedPrefix =
      'memex_agent_notification_permission_prompted_';

  /// Per-user workspace storage preference keys.
  static const String _keyStorageLocationPrefix = 'memex_storage_location_';
  static const String _keyCustomDataRootPathPrefix =
      'memex_custom_data_root_path_';
  static const String _keyAutoBackupEnabledPrefix =
      'memex_auto_backup_enabled_';
  static const String _keyAutoBackupRetentionDaysPrefix =
      'memex_auto_backup_retention_days_';
  static const String _keyAutoBackupMaxBytesPrefix =
      'memex_auto_backup_max_bytes_';
  static const String _keyLastAutoBackupAtPrefix = 'memex_last_auto_backup_at_';
  static const String _keyLastAutoBackupFingerprintPrefix =
      'memex_last_auto_backup_fingerprint_';
  static const String _keyAndroidBackupTreeUriPrefix =
      'memex_android_backup_tree_uri_';
  static const String _keyAndroidBackupTreeNamePrefix =
      'memex_android_backup_tree_name_';

  static const int defaultAutoBackupRetentionDays = 30;
  static const int autoBackupRetentionForever = -1;
  static const List<int> autoBackupRetentionDayOptions = <int>[7, 14, 30, 90];
  static const int defaultAutoBackupMaxBytes = 2 * 1024 * 1024 * 1024;
  static const List<int> autoBackupMaxBytesOptions = <int>[
    512 * 1024 * 1024,
    1024 * 1024 * 1024,
    defaultAutoBackupMaxBytes,
    5 * 1024 * 1024 * 1024,
    10 * 1024 * 1024 * 1024,
  ];

  static final Logger _logger = getLogger('UserStorage');
  static const MethodChannel _storageChannel =
      MethodChannel('com.memexlab.memex/storage');

  /// Get the global l10n instance
  /// Throws an exception if not initialized (should be initialized in main())
  static AppLocalizationsExt get l10n {
    if (_l10n == null) {
      throw Exception(
          'l10n not initialized. Call UserStorage.initL10n() during app initialization.');
    }
    return _l10n!;
  }

  /// Global notifier for the active locale, used to rebuild the app on change.
  static final ValueNotifier<Locale> localeNotifier =
      ValueNotifier<Locale>(const Locale('en'));

  /// Locales that have corresponding l10n files (must match app_localizations_ext).
  static const Locale fallbackLocale = Locale('en');
  static const List<Locale> supportedLocales = supportedLanguageLocales;
  static const List<String> supportedLanguageCodes = supportedLanguageTags;

  static String localeTag(Locale locale) {
    final parts = <String>[locale.languageCode];
    if (locale.scriptCode != null && locale.scriptCode!.isNotEmpty) {
      parts.add(locale.scriptCode!);
    }
    if (locale.countryCode != null && locale.countryCode!.isNotEmpty) {
      parts.add(locale.countryCode!);
    }
    return parts.join('_');
  }

  static Locale localeFromTag(String tag) {
    final parts = tag
        .replaceAll('-', '_')
        .split('_')
        .where((part) => part.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) {
      return fallbackLocale;
    }
    if (parts.length == 1) {
      return Locale(parts[0]);
    }

    final regionOrScript = parts[1];
    if (regionOrScript.length == 4) {
      return Locale.fromSubtags(
        languageCode: parts[0],
        scriptCode: regionOrScript,
        countryCode: parts.length > 2 ? parts[2] : null,
      );
    }

    return Locale(parts[0], regionOrScript);
  }

  /// Returns [locale] if the app has l10n for it, otherwise English.
  static Locale resolveToSupportedLocale(Locale locale) {
    final normalized = locale.countryCode == 'Hant'
        ? Locale.fromSubtags(
            languageCode: locale.languageCode,
            scriptCode: locale.countryCode,
          )
        : locale;

    for (final supported in supportedLocales) {
      if (localeTag(supported) == localeTag(normalized)) {
        return supported;
      }
    }

    for (final supported in supportedLocales) {
      if (supported.languageCode == normalized.languageCode &&
          supported.scriptCode == null &&
          supported.countryCode == null) {
        return supported;
      }
    }
    return fallbackLocale;
  }

  static void _applyResolvedLocale(Locale locale) {
    _l10n = lookupAppLocalizationsExt(locale);
    if (localeNotifier.value != locale) {
      localeNotifier.value = locale;
    }
  }

  /// Initialize the global l10n instance
  /// Must be called during app initialization (in main())
  /// Uses English if the user locale has no matching l10n file.
  static Future<void> initL10n() async {
    final locale = await getLocale();
    _applyResolvedLocale(resolveToSupportedLocale(locale));
    await isPersonaVoicePilotEnabled();
  }

  /// Get stored userId
  static Future<String?> getUserId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyUserId);
    } catch (e) {
      return null;
    }
  }

  /// Save userId
  ///
  /// [userId] user-entered ID
  static Future<void> saveUser(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUserId, userId);
    } catch (e) {
      throw Exception(UserStorage.l10n.saveUserInfoFailed(e));
    }
  }

  /// Clear user info (used on logout)
  static Future<void> clearUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyUserId);
    } catch (e) {
      // ignore error
    }
  }

  static String _latestSuperAgentHomeSessionIdKey(String userId) {
    return '$_keyLatestSuperAgentHomeSessionIdPrefix$userId';
  }

  static String _memexAgentNotificationPermissionPromptedKey(String userId) {
    return '$_keyMemexAgentNotificationPermissionPromptedPrefix$userId';
  }

  /// Whether [key] represents state owned by the current device/OS rather
  /// than portable user settings.
  ///
  /// These values must not cross devices through backup and restore. For
  /// example, Android notification permission is reset by the OS on a fresh
  /// install, so restoring an old "already prompted" marker could prevent the
  /// app from explaining the permission on the new device.
  static bool isDeviceLocalPreferenceKey(String key) {
    return key == _keySemanticSearchEnabled ||
        key == _keyPersonaVoicePilotEnabled ||
        key.startsWith(_keyMemexAgentNotificationPermissionPromptedPrefix);
  }

  static Future<String?> getLatestSuperAgentHomeSessionId() async {
    try {
      final userId = await getUserId();
      if (userId == null || userId.isEmpty) return null;

      final prefs = await SharedPreferences.getInstance();
      final sessionId =
          prefs.getString(_latestSuperAgentHomeSessionIdKey(userId))?.trim();
      return sessionId == null || sessionId.isEmpty ? null : sessionId;
    } catch (e) {
      return null;
    }
  }

  static Future<void> setLatestSuperAgentHomeSessionId(String sessionId) async {
    final normalized = sessionId.trim();
    if (normalized.isEmpty) return;

    try {
      final userId = await getUserId();
      if (userId == null || userId.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _latestSuperAgentHomeSessionIdKey(userId),
        normalized,
      );
    } catch (e) {
      // Cache misses are non-fatal; callers fall back to session discovery.
    }
  }

  static Future<void> clearLatestSuperAgentHomeSessionId() async {
    try {
      final userId = await getUserId();
      if (userId == null || userId.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_latestSuperAgentHomeSessionIdKey(userId));
    } catch (e) {
      // Cache misses are non-fatal.
    }
  }

  static Future<bool> hasPromptedMemexAgentNotificationPermission() async {
    try {
      final userId = await getUserId();
      if (userId == null || userId.isEmpty) return false;

      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(
            _memexAgentNotificationPermissionPromptedKey(userId),
          ) ??
          false;
    } catch (e) {
      return false;
    }
  }

  static Future<void> setMemexAgentNotificationPermissionPrompted() async {
    try {
      final userId = await getUserId();
      if (userId == null || userId.isEmpty) return;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(
        _memexAgentNotificationPermissionPromptedKey(userId),
        true,
      );
    } catch (e) {
      // Cache misses are non-fatal; callers can continue without the marker.
    }
  }

  /// Check if user is saved
  static Future<bool> hasUser() async {
    final userId = await getUserId();
    return userId != null && userId.isNotEmpty;
  }

  static const String _keyLLMConfigs = 'llm_client_configs';
  static const String _keyDefaultLLMConfigKey = 'default_llm_config_key';
  static const String _keyModelCatalogs = 'model_catalog_v1';

  /// Secrets of each LLMConfig, by config key, kept in [SecretStorage].
  static const String _keyLLMConfigSecrets = 'llm_config_secrets';
  static const _secretExtraKeys = ['accessKeyId', 'secretAccessKey'];

  static bool _hasSecrets(LLMConfig c) =>
      c.apiKey.isNotEmpty ||
      _secretExtraKeys.any((k) => (c.extra[k] as String? ?? '').isNotEmpty);

  static LLMConfig _withSecrets(LLMConfig c, dynamic secrets) {
    if (secrets is! Map) return c;
    return c.copyWith(
      apiKey: secrets['apiKey'] as String? ?? '',
      extra: {
        ...c.extra,
        for (final k in _secretExtraKeys)
          if (secrets[k] != null) k: secrets[k],
      },
    );
  }

  /// Get stored LLM config list. Creates default config if none.
  static Future<List<LLMConfig>> getLLMConfigs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_keyLLMConfigs);

      String? secretsJson;
      try {
        secretsJson = await SecretStorage.read(_keyLLMConfigSecrets);
      } catch (e) {
        _logger.warning('Failed to read LLM config secrets from keystore: $e');
      }
      final secrets = secretsJson == null
          ? const <String, dynamic>{}
          : jsonDecode(secretsJson) as Map<String, dynamic>;

      List<LLMConfig> configs = [];
      bool changed = false;
      if (jsonString != null) {
        final List<dynamic> jsonList = jsonDecode(jsonString);
        final all = jsonList.map((j) => LLMConfig.fromJson(j)).toList();
        configs =
            all.where((c) => !LLMConfig.removedTypes.contains(c.type)).toList();
        // Saving below rewrites the keystore map without the dropped keys.
        if (configs.length != all.length) changed = true;
        configs = configs.map((config) {
          // A plain secret comes from an older version or a restored backup:
          // it wins, and saving below moves it to the keystore.
          if (_hasSecrets(config)) {
            changed = true;
            return config;
          }
          return _withSecrets(config, secrets[config.key]);
        }).toList();
      }

      // Ensure default Gpt config exists
      if (!configs.any((c) => c.key == LLMConfig.defaultClientKey)) {
        configs.add(LLMConfig.createDefaultClientConfig());
        changed = true;
      }

      // if changed (e.g. default config added), save back
      if (changed) {
        await saveLLMConfigs(configs);
      }

      return configs;
    } catch (e) {
      // on error return default list
      return [];
    }
  }

  /// Save LLM config list
  static Future<void> saveLLMConfigs(List<LLMConfig> configs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Keystore first: if the app dies in between, the plain copy still
      // in prefs is migrated again on the next read.
      await SecretStorage.write(
        _keyLLMConfigSecrets,
        jsonEncode({
          for (final c in configs)
            if (_hasSecrets(c))
              c.key: {
                'apiKey': c.apiKey,
                for (final k in _secretExtraKeys)
                  if (c.extra[k] != null) k: c.extra[k],
              },
        }),
      );
      final jsonString = jsonEncode(configs
          .map((c) => c
              .copyWith(
                apiKey: '',
                extra: Map.of(c.extra)
                  ..removeWhere((k, _) => _secretExtraKeys.contains(k)),
              )
              .toJson())
          .toList());
      await prefs.setString(_keyLLMConfigs, jsonString);

      final defaultKey = prefs.getString(_keyDefaultLLMConfigKey);
      if (defaultKey != null && !configs.any((c) => c.key == defaultKey)) {
        if (configs.any((c) => c.key == LLMConfig.defaultClientKey)) {
          await prefs.setString(
              _keyDefaultLLMConfigKey, LLMConfig.defaultClientKey);
        } else {
          await prefs.remove(_keyDefaultLLMConfigKey);
        }
      }
    } catch (e) {
      throw Exception(UserStorage.l10n.saveLlmConfigFailed(e));
    }
  }

  /// Cached model lists. A version mismatch drops the cache instead of guessing.
  static Future<ModelCatalog?> loadModelCatalog(
    String providerType,
    String baseUrl,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyModelCatalogs);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['version'] != ModelCatalog.storeVersion) {
        return null;
      }
      final buckets = decoded['buckets'];
      if (buckets is! Map) return null;
      final bucket = buckets[ModelCatalog.cacheKey(providerType, baseUrl)];
      if (bucket is! Map) return null;
      return ModelCatalog.fromJson(Map<String, dynamic>.from(bucket));
    } catch (e) {
      return null;
    }
  }

  static Future<void> saveModelCatalog(ModelCatalog catalog) async {
    final prefs = await SharedPreferences.getInstance();
    final buckets = <String, dynamic>{};
    final raw = prefs.getString(_keyModelCatalogs);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map &&
            decoded['version'] == ModelCatalog.storeVersion &&
            decoded['buckets'] is Map) {
          buckets.addAll(Map<String, dynamic>.from(decoded['buckets'] as Map));
        }
      } catch (e) {
        // The old cache is unreadable. Replace it with this catalog.
      }
    }
    buckets[catalog.cacheKeyValue] = catalog.toJson();
    await prefs.setString(
      _keyModelCatalogs,
      jsonEncode({
        'version': ModelCatalog.storeVersion,
        'buckets': buckets,
      }),
    );
  }

  /// Get the globally selected default LLM config key.
  ///
  /// Agents without an explicit model selection use this key. The legacy
  /// `default` config remains the fallback so existing installs keep working.
  static Future<String> getDefaultLLMConfigKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final configs = await getLLMConfigs();
      final storedKey = prefs.getString(_keyDefaultLLMConfigKey);

      if (storedKey != null && configs.any((c) => c.key == storedKey)) {
        return storedKey;
      }

      final fallbackKey =
          configs.any((c) => c.key == LLMConfig.defaultClientKey)
              ? LLMConfig.defaultClientKey
              : configs.isNotEmpty
                  ? configs.first.key
                  : LLMConfig.defaultClientKey;

      if (configs.any((c) => c.key == fallbackKey)) {
        await prefs.setString(_keyDefaultLLMConfigKey, fallbackKey);
      }
      return fallbackKey;
    } catch (e) {
      return LLMConfig.defaultClientKey;
    }
  }

  /// Set the globally selected default LLM config key.
  static Future<void> setDefaultLLMConfigKey(String configKey) async {
    final configs = await getLLMConfigs();
    final exists = configs.any((c) => c.key == configKey);
    if (!exists) {
      final availableKeys = configs.map((c) => c.key).join(', ');
      throw Exception(
          'Invalid default LLM Config Key: $configKey. Available keys: $availableKeys');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDefaultLLMConfigKey, configKey);
  }

  static const String _keyLanguage = 'language';

  /// Get the preferred prompt locale for LLM interactions
  ///
  /// Returns the stored prompt locale preference, defaulting to the user's
  /// system locale if not set.
  static Future<Locale> getLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final languageString = prefs.getString(_keyLanguage);
      if (languageString == null) {
        return PlatformDispatcher.instance.locale;
      }

      // Parse locale string (format: "pt" or "pt_BR").
      return localeFromTag(languageString);
    } catch (e) {
      return PlatformDispatcher
          .instance.locale; // Default to system locale on error
    }
  }

  /// Set the preferred prompt locale for LLM interactions
  ///
  /// [locale] The prompt locale to use
  static Future<void> setLocale(Locale locale) async {
    try {
      final resolved = resolveToSupportedLocale(locale);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLanguage, localeTag(resolved));
      _applyResolvedLocale(resolved);
    } catch (e) {
      // Ignore errors
    }
  }

  static const String _keyAgentConfigs = 'agent_configs';
  static const String _keyUseLocalSpeechToText = 'use_local_speech_to_text';
  static const String _keySuperAgentRunMode = 'super_agent_run_mode';

  /// Persisted run mode for the SuperAgent home entry ('auto' | 'confirm' |
  /// 'read_only'). Defaults to 'auto'.
  static Future<String> getSuperAgentRunMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keySuperAgentRunMode) ?? 'auto';
    } catch (e) {
      return 'auto';
    }
  }

  static Future<void> setSuperAgentRunMode(String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keySuperAgentRunMode, value);
    } catch (e) {
      // Non-fatal: mode falls back to in-memory state for this session.
    }
  }

  /// Get specified agent config
  static Future<AgentConfig> getAgentConfig(String agentId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString('${_keyAgentConfigs}_$agentId');

      if (jsonString != null) {
        return AgentConfig.fromJson(jsonDecode(jsonString));
      }
    } catch (e) {
      // Ignore errors
    }
    // Default config
    return const AgentConfig();
  }

  /// Save specified agent config
  static Future<void> saveAgentConfig(
      String agentId, AgentConfig config) async {
    final allConfigs = await getLLMConfigs();
    final availableKeys = allConfigs.map((c) => c.key).join(', ');

    // Validate llmConfigKey if present
    if (config.llmConfigKey != null && config.llmConfigKey!.isNotEmpty) {
      final exists = allConfigs.any((c) => c.key == config.llmConfigKey);
      if (!exists) {
        throw Exception(
            'Invalid LLM Config Key: ${config.llmConfigKey}. Available keys: $availableKeys');
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = jsonEncode(config.toJson());
      await prefs.setString('${_keyAgentConfigs}_$agentId', jsonString);
    } catch (e) {
      if (e.toString().contains('Invalid LLM Config Key')) {
        rethrow;
      }
      throw Exception('Failed to save agent config: $e');
    }
  }

  /// Off by default: transcription goes to the configured cloud model (D-011)
  /// unless the user turns on the local Whisper in Portuguese (F2-11).
  static Future<bool> getUseLocalSpeechToText() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyUseLocalSpeechToText) ?? false;
    } catch (e) {
      return false;
    }
  }

  static Future<void> setUseLocalSpeechToText(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyUseLocalSpeechToText, value);
    } catch (e) {
      throw Exception('Failed to save speech preference: $e');
    }
  }

  static Future<void> resetUseLocalSpeechToText() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyUseLocalSpeechToText);
    } catch (e) {
      throw Exception('Failed to reset speech preference: $e');
    }
  }

  static Future<LocationContextConfig> getLocationContextConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_keyLocationContextConfig);
      if (jsonString == null || jsonString.isEmpty) {
        return const LocationContextConfig();
      }
      return LocationContextConfig.fromJson(
        jsonDecode(jsonString) as Map<String, dynamic>,
      );
    } catch (e) {
      _logger.warning('Failed to load location context config: $e');
      return const LocationContextConfig();
    }
  }

  static Future<void> saveLocationContextConfig(
    LocationContextConfig config,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _keyLocationContextConfig,
        jsonEncode(config.toJson()),
      );
    } catch (e) {
      throw Exception('Failed to save location context config: $e');
    }
  }

  static Future<Map<String, dynamic>> getGeocodingCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_keyGeocodingCache);
      if (jsonString == null || jsonString.isEmpty) return {};
      return jsonDecode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      _logger.warning('Failed to load geocoding cache: $e');
      return {};
    }
  }

  static Future<void> saveGeocodingCache(Map<String, dynamic> cache) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyGeocodingCache, jsonEncode(cache));
    } catch (e) {
      _logger.warning('Failed to save geocoding cache: $e');
    }
  }

  /// Reset LLM config to default
  static Future<void> resetLLMConfigs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyLLMConfigs);
      await prefs.remove(_keyDefaultLLMConfigKey);
      await SecretStorage.delete(_keyLLMConfigSecrets);
      // Force reload to ensure defaults are re-populated
      await getLLMConfigs();
    } catch (e) {
      throw Exception('Failed to reset LLM configs: $e');
    }
  }

  /// Reset all agent configs to default
  static Future<void> resetAllAgentConfigs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      for (final key in keys) {
        if (key.startsWith('${_keyAgentConfigs}_')) {
          await prefs.remove(key);
        }
      }
    } catch (e) {
      throw Exception('Failed to reset agent configs: $e');
    }
  }

  /// Helper: Get the effective LLMConfig for an agent.
  /// If [defaultClientKey] is provided, it is used as the fallback/verification target.
  /// If the agent has no config, or the config key is invalid:
  /// - If [defaultClientKey] is provided, tries to use that.
  /// - If still not found, THROWS Exception (strict mode).
  static Future<LLMConfig> getAgentLLMConfig(String agentId,
      {String? defaultClientKey}) async {
    final agentConfig = await getAgentConfig(agentId);
    final allConfigs = await getLLMConfigs();

    String? keyToUse = agentConfig.llmConfigKey;

    // If no user-set key, use the provided default for this agent
    if (keyToUse == null || keyToUse.isEmpty) {
      keyToUse = defaultClientKey == LLMConfig.defaultClientKey
          ? await getDefaultLLMConfigKey()
          : defaultClientKey;
    }

    if (keyToUse == null) {
      throw Exception(
          'No LLM config found for agent $agentId and no default key provided.');
    }

    try {
      return allConfigs.firstWhere((c) => c.key == keyToUse);
    } catch (e) {
      throw Exception(
          'LLM config not found for agent $agentId (key: $keyToUse)');
    }
  }

  /// Build an [LLMClient] and [ModelConfig] directly from an [LLMConfig].
  ///
  /// This is the core factory used by [getAgentLLMResources] and can also be
  /// called standalone (e.g. for model connectivity tests with unsaved configs).
  /// Throws on invalid config or missing credentials.
  static Future<({LLMClient client, ModelConfig modelConfig})>
      buildLLMResources(LLMConfig llmConfig) async {
    // Use proxy URL from LLM config if set
    String? proxyUrl = llmConfig.proxyUrl;

    LLMClient client;
    switch (llmConfig.type) {
      case LLMConfig.typeGemini:
        final effectiveApiKey = llmConfig.getEffectiveApiKey();
        if (effectiveApiKey.isEmpty) {
          throw InvalidModelConfigException('LLM API Key is empty');
        }
        client = GeminiClient(
          apiKey: effectiveApiKey,
          proxyUrl: proxyUrl,
        );
        break;
      case LLMConfig.typeGeminiOauth:
        final accessToken = await GeminiAuthService.getValidAccessToken();
        if (accessToken == null) {
          throw InvalidModelConfigException('Gemini OAuth not authorized.');
        }
        client = GeminiOAuthClient(
          proxyUrl: proxyUrl,
        );
        break;
      case LLMConfig.typeResponses:
        final effectiveApiKey = llmConfig.getEffectiveApiKey();
        if (effectiveApiKey.isEmpty) {
          throw InvalidModelConfigException('LLM API Key is empty');
        }
        client = ResponsesClient(
          apiKey: effectiveApiKey,
          baseUrl: llmConfig.baseUrl,
          proxyUrl: proxyUrl,
        );
        break;
      case LLMConfig.typeChatCompletion:
        final effectiveApiKey = llmConfig.getEffectiveApiKey();
        if (effectiveApiKey.isEmpty) {
          throw InvalidModelConfigException('LLM API Key is empty');
        }
        client = OpenAIClient(
          apiKey: effectiveApiKey,
          baseUrl: llmConfig.baseUrl,
          proxyUrl: proxyUrl,
        );
        break;
      case LLMConfig.typeClaude:
        final effectiveApiKey = llmConfig.getEffectiveApiKey();
        if (effectiveApiKey.isEmpty) {
          throw InvalidModelConfigException('LLM API Key is empty');
        }
        client = ClaudeClient(
          apiKey: effectiveApiKey,
          baseUrl: llmConfig.baseUrl.isNotEmpty
              ? llmConfig.baseUrl
              : 'https://api.anthropic.com',
          proxyUrl: proxyUrl,
        );
        break;
      case LLMConfig.typeClaudeOauth:
        final token = await ClaudeAuthService.getValidAccessToken();
        if (token == null) {
          throw InvalidModelConfigException('Claude OAuth not authorized.');
        }
        client = ClaudeClient(
          apiKey: '',
          baseUrl: llmConfig.baseUrl.isNotEmpty
              ? llmConfig.baseUrl
              : 'https://api.anthropic.com',
          client: ClaudeAuthService.createOAuthDio(proxyUrl),
          proxyUrl: proxyUrl,
        );
        break;
      case LLMConfig.typeBedrockClaude:
        final extra = llmConfig.extra;
        final accessKeyId = extra['accessKeyId'] as String? ?? '';
        final secretAccessKey = extra['secretAccessKey'] as String? ?? '';
        final region = extra['region'] as String? ?? 'us-west-2';

        if (accessKeyId.isEmpty || secretAccessKey.isEmpty) {
          throw Exception(
              'Bedrock validation failed: accessKeyId or secretAccessKey is empty');
        }

        client = BedrockClaudeClient(
          region: region,
          accessKeyId: accessKeyId,
          secretAccessKey: secretAccessKey,
          proxyUrl: proxyUrl,
        );
        break;
      case LLMConfig.typeOpenAiOauth:
        final accessToken = await OpenAiAuthService.getValidAccessToken();
        if (accessToken == null) {
          throw InvalidModelConfigException('OpenAI OAuth not authorized.');
        }
        final tokens = await OpenAiAuthService.getSavedTokens();
        client = CodexResponsesClient(
          accessToken: accessToken,
          accessTokenProvider: OpenAiAuthService.getValidAccessToken,
          accountId: tokens?['accountId'] as String?,
          baseUrl: llmConfig.baseUrl.isNotEmpty
              ? llmConfig.baseUrl
              : 'https://chatgpt.com/backend-api/codex',
          proxyUrl: proxyUrl,
        );
        break;
      // Providers compatible with OpenAI Chat Completions
      case LLMConfig.typeOpenRouter:
      case LLMConfig.typeOllama:
      case LLMConfig.typeMemex:
        client = OpenAIClient(
          apiKey: llmConfig.getEffectiveApiKey(),
          baseUrl: llmConfig.baseUrl,
          proxyUrl: proxyUrl,
        );
        break;
      default:
        throw InvalidModelConfigException(
            'Unknown LLM type: ${llmConfig.type}');
    }

    var effectiveModel = llmConfig.modelId;
    if (llmConfig.type == LLMConfig.typeClaudeOauth ||
        llmConfig.type == LLMConfig.typeClaude) {
      effectiveModel = effectiveModel
          .replaceAll('claude-haiku-5.5', 'claude-haiku-5-5')
          .replaceAll('claude-sonnet-5.5', 'claude-sonnet-5-5')
          .replaceAll('claude-opus-5.5', 'claude-opus-5-5')
          .replaceAll('-5.5', '-5-5')
          .replaceAll('-4.5', '-4-5');
    }

    // Create ModelConfig
    final modelConfig = ModelConfig(
      model: effectiveModel,
      maxTokens: llmConfig.maxTokens,
      temperature: llmConfig.temperature,
      topP: llmConfig.topP,
      extra: llmConfig.extra,
    );

    return (client: client, modelConfig: modelConfig);
  }

  static const String _keyFallbackEnabled = 'llm_fallback_enabled';
  static const String _keyFallbackOrder = 'llm_fallback_order';

  static const String _keyLinkPreview = 'link_preview_enabled';
  static const String _keyPersonaExtraTurns = 'persona_extra_turns';
  static const String _keySemanticSearchEnabled = 'semantic_search_enabled';
  static const String _keyPersonaVoicePilotEnabled =
      'persona_voice_pilot_enabled';
  static const String _keyTodoShortcutSettings = 'todo_shortcut_settings';
  static const String _keyActiveAssistantSettings = 'active_assistant_settings';
  static const String _keyActiveAssistantDismissedBriefing =
      'active_assistant_dismissed_briefing';
  static const String _keyActiveAssistantStalledSnooze =
      'active_assistant_stalled_snooze';
  static const String _keyCardTaskStates = 'card_task_states';
  static const String _keyActiveAssistantPersonaSuggestions =
      'active_assistant_persona_suggestions';

  static String? _normalizeUserId(String? userId) {
    final normalized = userId?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    return normalized;
  }

  static String _scopedActiveAssistantKey(String baseKey, String? userId) {
    final normalized = _normalizeUserId(userId);
    if (normalized == null) return baseKey;
    return '${baseKey}_$normalized';
  }

  static ActiveAssistantSettings _applyRestrictiveLegacySettings(
    ActiveAssistantSettings legacy,
  ) {
    final defaults = ActiveAssistantSettings.defaults;
    final hasActiveDismissalPause =
        legacy.consecutiveDismissals >= 2 && legacy.lastDismissedAtIso != null;
    return defaults.copyWith(
      morningBriefingEnabled:
          defaults.morningBriefingEnabled && legacy.morningBriefingEnabled,
      afternoonBriefingEnabled:
          defaults.afternoonBriefingEnabled && legacy.afternoonBriefingEnabled,
      stalledReminderEnabled:
          defaults.stalledReminderEnabled && legacy.stalledReminderEnabled,
      personaSuggestionsEnabled: defaults.personaSuggestionsEnabled &&
          legacy.personaSuggestionsEnabled,
      maxPersonaSuggestionsPerDay: legacy.maxPersonaSuggestionsPerDay <
              defaults.maxPersonaSuggestionsPerDay
          ? legacy.maxPersonaSuggestionsPerDay
          : defaults.maxPersonaSuggestionsPerDay,
      quietHoursEnabled: defaults.quietHoursEnabled || legacy.quietHoursEnabled,
      silencedUntilIso: legacy.silencedUntilIso,
      consecutiveDismissals:
          hasActiveDismissalPause ? legacy.consecutiveDismissals : 0,
      lastDismissedAtIso:
          hasActiveDismissalPause ? legacy.lastDismissedAtIso : null,
      clearLastDismissedAt: !hasActiveDismissalPause,
    );
  }

  static ActiveAssistantSettings? _parseActiveAssistantSettingsRaw(
    String? raw,
  ) {
    if (raw == null) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return ActiveAssistantSettings.fromJson(decoded.cast<String, dynamic>());
  }

  static Future<ActiveAssistantSettings> getActiveAssistantSettings() async {
    return getActiveAssistantSettingsForUser(await getUserId());
  }

  static Future<ActiveAssistantSettings> getActiveAssistantSettingsForUser(
    String? userId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final normalized = _normalizeUserId(userId);
      final key = _scopedActiveAssistantKey(
        _keyActiveAssistantSettings,
        normalized,
      );
      final scoped = _parseActiveAssistantSettingsRaw(prefs.getString(key));
      if (scoped != null) return scoped;
      if (normalized != null) {
        // Upgraded install with no scoped settings yet: preserve restrictive
        // guards (silence, disabled features, quiet hours, active pause) from
        // the legacy global key read-only, without migrating or deleting it.
        final legacy = _parseActiveAssistantSettingsRaw(
          prefs.getString(_keyActiveAssistantSettings),
        );
        if (legacy != null) {
          return _applyRestrictiveLegacySettings(legacy);
        }
      }
      return ActiveAssistantSettings.defaults;
    } catch (_) {
      return ActiveAssistantSettings.defaults;
    }
  }

  static Future<void> setActiveAssistantSettings(
    ActiveAssistantSettings settings,
  ) async {
    await setActiveAssistantSettingsForUser(await getUserId(), settings);
  }

  /// Writes [settings] only if [userId] still matches the active stored user.
  /// Returns false and performs no write if the account changed concurrently.
  static Future<bool> setActiveAssistantSettingsForUser(
    String? userId,
    ActiveAssistantSettings settings,
  ) async {
    final normalized = _normalizeUserId(userId);
    final current = _normalizeUserId(await getUserId());
    if (current != normalized) return false;

    final prefs = await SharedPreferences.getInstance();
    final key = _scopedActiveAssistantKey(
      _keyActiveAssistantSettings,
      normalized,
    );
    await prefs.setString(
      key,
      jsonEncode(settings.toJson()),
    );
    return true;
  }

  static Future<String?> getActiveAssistantDismissedBriefingKey() async {
    return getActiveAssistantDismissedBriefingKeyForUser(await getUserId());
  }

  static Future<String?> getActiveAssistantDismissedBriefingKeyForUser(
    String? userId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _scopedActiveAssistantKey(
        _keyActiveAssistantDismissedBriefing,
        userId,
      );
      // Never attribute or leak legacy dismissed briefings to a named account
      // without proven ownership. Unscoped (null/empty userId) reads legacy.
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setActiveAssistantDismissedBriefingKey(
      String? key) async {
    await setActiveAssistantDismissedBriefingKeyForUser(
      await getUserId(),
      key,
    );
  }

  static Future<bool> setActiveAssistantDismissedBriefingKeyForUser(
    String? userId,
    String? key,
  ) async {
    final normalized = _normalizeUserId(userId);
    final current = _normalizeUserId(await getUserId());
    if (current != normalized) return false;

    final prefs = await SharedPreferences.getInstance();
    final storageKey = _scopedActiveAssistantKey(
      _keyActiveAssistantDismissedBriefing,
      normalized,
    );
    if (key == null) {
      await prefs.remove(storageKey);
    } else {
      await prefs.setString(storageKey, key);
    }
    return true;
  }

  static Future<Map<String, String>>
      getActiveAssistantStalledSnoozeMap() async {
    return getActiveAssistantStalledSnoozeMapForUser(await getUserId());
  }

  static Future<Map<String, String>> getActiveAssistantStalledSnoozeMapForUser(
    String? userId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _scopedActiveAssistantKey(
        _keyActiveAssistantStalledSnooze,
        userId,
      );
      // Never read, copy, resurrect, or emit metrics for legacy snoozed
      // taskIds/dates on a named account without proven ownership.
      final raw = prefs.getString(key);
      if (raw == null) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return const {};
    }
  }

  static Future<void> setActiveAssistantStalledSnoozeMap(
    Map<String, String> map,
  ) async {
    await setActiveAssistantStalledSnoozeMapForUser(await getUserId(), map);
  }

  static Future<bool> setActiveAssistantStalledSnoozeMapForUser(
    String? userId,
    Map<String, String> map,
  ) async {
    final normalized = _normalizeUserId(userId);
    final current = _normalizeUserId(await getUserId());
    if (current != normalized) return false;

    final prefs = await SharedPreferences.getInstance();
    final key = _scopedActiveAssistantKey(
      _keyActiveAssistantStalledSnooze,
      normalized,
    );
    if (map.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(
        key,
        jsonEncode(map),
      );
    }
    return true;
  }

  static Future<String?> getActiveAssistantPersonaSuggestionsRaw() async {
    return getActiveAssistantPersonaSuggestionsRawForUser(await getUserId());
  }

  static Future<String?> getActiveAssistantPersonaSuggestionsRawForUser(
    String? userId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _scopedActiveAssistantKey(
        _keyActiveAssistantPersonaSuggestions,
        userId,
      );
      // Never expose legacy personal suggestion text across accounts.
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  /// Task-block state per record id, kept as one JSON map. A null [state]
  /// removes the record's entry. Read errors propagate so a write never
  /// wipes other records' entries.
  static Future<CardTaskState?> getCardTaskState(String cardId) async {
    final entry = (await _readCardTaskStates())[cardId];
    return CardTaskState.fromJson(entry);
  }

  static Future<void> setCardTaskState(
    String cardId,
    CardTaskState? state,
  ) async {
    final map = await _readCardTaskStates();
    if (state == null) {
      map.remove(cardId);
    } else {
      map[cardId] = state.toJson();
    }
    final prefs = await SharedPreferences.getInstance();
    if (map.isEmpty) {
      await prefs.remove(_keyCardTaskStates);
    } else {
      await prefs.setString(_keyCardTaskStates, jsonEncode(map));
    }
  }

  static Future<Map<String, dynamic>> _readCardTaskStates() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyCardTaskStates);
    if (raw == null) return {};
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('card task states is not a JSON map');
    }
    return decoded.map((key, value) => MapEntry(key.toString(), value));
  }

  static Future<void> setActiveAssistantPersonaSuggestionsRaw(
    String json,
  ) async {
    await setActiveAssistantPersonaSuggestionsRawForUser(
      await getUserId(),
      json,
    );
  }

  static Future<bool> setActiveAssistantPersonaSuggestionsRawForUser(
    String? userId,
    String json,
  ) async {
    final normalized = _normalizeUserId(userId);
    final current = _normalizeUserId(await getUserId());
    if (current != normalized) return false;

    final prefs = await SharedPreferences.getInstance();
    final key = _scopedActiveAssistantKey(
      _keyActiveAssistantPersonaSuggestions,
      normalized,
    );
    await prefs.setString(key, json);
    return true;
  }

  static Future<TodoShortcutSettings> getTodoShortcutSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyTodoShortcutSettings);
      if (raw == null) return TodoShortcutSettings.defaults;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return TodoShortcutSettings.defaults;
      return TodoShortcutSettings.fromJson(decoded.cast<String, dynamic>());
    } catch (_) {
      return TodoShortcutSettings.defaults;
    }
  }

  static Future<void> setTodoShortcutSettings(
    TodoShortcutSettings settings,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyTodoShortcutSettings,
      jsonEncode(settings.toJson()),
    );
  }

  /// Whether link previews (which contact the linked site) are on. Off by default.
  static Future<bool> isLinkPreviewEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyLinkPreview) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setLinkPreviewEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyLinkPreview, enabled);
  }

  /// Extra model calls a main-chat turn may spend on personas that join late
  /// or answer back (D-101). 0, the default, keeps every turn in one call.
  static const personaExtraTurnOptions = [0, 1, 3, 5];

  static Future<int> getPersonaExtraTurns() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getInt(_keyPersonaExtraTurns) ?? 0;
      return personaExtraTurnOptions.contains(value) ? value : 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> setPersonaExtraTurns(int turns) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyPersonaExtraTurns, turns);
  }

  /// Whether local semantic search is on. Off by default.
  static Future<bool> isSemanticSearchEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keySemanticSearchEnabled) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setSemanticSearchEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySemanticSearchEnabled, enabled);
  }

  /// Whether the F21 reversible persona voice pilot (D-103) is enabled.
  /// On by default (D-107) until the user turns it off; device-local and excluded from backup/sync.
  static Future<bool> isPersonaVoicePilotEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getBool(_keyPersonaVoicePilotEnabled) ?? true;
      VoiceComposer.enabled = value;
      return value;
    } catch (_) {
      VoiceComposer.enabled = false;
      return false;
    }
  }

  static Future<void> setPersonaVoicePilotEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyPersonaVoicePilotEnabled, enabled);
    VoiceComposer.enabled = enabled;
  }

  /// Whether automatic model fallback is enabled.
  static Future<bool> isFallbackEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyFallbackEnabled) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Toggle automatic model fallback.
  static Future<void> setFallbackEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyFallbackEnabled, enabled);
  }

  /// Get the user-configured fallback order (list of LLMConfig keys).
  static Future<List<String>> getFallbackOrder() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_keyFallbackOrder) ?? <String>[];
    } catch (_) {
      return <String>[];
    }
  }

  /// Set the user-configured fallback order (list of LLMConfig keys).
  static Future<void> setFallbackOrder(List<String> order) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyFallbackOrder, order);
  }

  /// Checks if an [LLMConfig] has valid credentials and is ready for use.
  static Future<bool> isConfigReady(LLMConfig config) async {
    if (!config.isValid) return false;
    try {
      switch (config.type) {
        case LLMConfig.typeOpenAiOauth:
          final token = await OpenAiAuthService.getValidAccessToken();
          return token != null;
        case LLMConfig.typeGeminiOauth:
          final token = await GeminiAuthService.getValidAccessToken();
          return token != null;
        case LLMConfig.typeClaudeOauth:
          final token = await ClaudeAuthService.getValidAccessToken();
          return token != null;
        default:
          return config.apiKey.isNotEmpty ||
              config.type == LLMConfig.typeOllama;
      }
    } catch (_) {
      return false;
    }
  }

  /// Default fallback provider priority when the user has not saved a custom
  /// order: OpenAI/ChatGPT → Claude/Anthropic → Gemini → other providers.
  static int defaultFallbackPriority(String type) {
    switch (type) {
      case LLMConfig.typeOpenAiOauth:
        return 0;
      case LLMConfig.typeResponses:
        return 1;
      case LLMConfig.typeChatCompletion:
        return 2;
      case LLMConfig.typeClaudeOauth:
        return 10;
      case LLMConfig.typeClaude:
        return 11;
      case LLMConfig.typeBedrockClaude:
        return 12;
      case LLMConfig.typeGeminiOauth:
        return 20;
      case LLMConfig.typeGemini:
        return 21;
      default:
        return 100;
    }
  }

  /// Sorts fallback candidates honoring [preferredOrder] first, then falling
  /// back to [defaultFallbackPriority] (OpenAI/ChatGPT → Claude → Gemini).
  static List<LLMConfig> sortFallbackConfigs(
    List<LLMConfig> configs,
    List<String> preferredOrder,
  ) {
    final sorted = List<LLMConfig>.from(configs);
    sorted.sort((a, b) {
      final indexA = preferredOrder.indexOf(a.key);
      final indexB = preferredOrder.indexOf(b.key);
      if (indexA != -1 && indexB != -1) return indexA.compareTo(indexB);
      if (indexA != -1) return -1;
      if (indexB != -1) return 1;
      return defaultFallbackPriority(a.type)
          .compareTo(defaultFallbackPriority(b.type));
    });
    return sorted;
  }

  /// Assembles the list of fallback candidates starting with [primaryConfig].
  static Future<List<FallbackCandidate>> getFallbackCandidates(
    LLMConfig primaryConfig,
  ) async {
    final candidates = <FallbackCandidate>[];

    // 1. Primary candidate
    try {
      final primaryRes = await buildLLMResources(primaryConfig);
      candidates.add(FallbackCandidate(
        key: primaryConfig.key,
        name: LLMConfig.displayName(primaryConfig.type),
        client: primaryRes.client,
        modelConfig: primaryRes.modelConfig,
      ));
    } catch (_) {
      // Primary couldn't even be built, continue to fallbacks
    }

    // 2. Remaining configs sorted by custom order or default OpenAI → Claude → Gemini
    final allConfigs = await getLLMConfigs();
    final preferredOrder = await getFallbackOrder();
    final remaining = sortFallbackConfigs(
      allConfigs.where((c) => c.key != primaryConfig.key).toList(),
      preferredOrder,
    );

    for (final cfg in remaining) {
      if (await isConfigReady(cfg)) {
        try {
          final res = await buildLLMResources(cfg);
          candidates.add(FallbackCandidate(
            key: cfg.key,
            name: LLMConfig.displayName(cfg.type),
            client: res.client,
            modelConfig: res.modelConfig,
          ));
        } catch (_) {}
      }
    }

    return candidates;
  }

  /// Get both the LLMClient and ModelConfig for an agent.
  /// This centralized method handles client creation and model configuration mapping.
  /// [defaultClientKey] specifies which default config to use if the agent hasn't selected one.
  static Future<({LLMClient client, ModelConfig modelConfig})>
      getAgentLLMResources(String agentId, {String? defaultClientKey}) async {
    final llmConfig =
        await getAgentLLMConfig(agentId, defaultClientKey: defaultClientKey);

    if (!llmConfig.isValid) {
      EventBusService.instance.emitEvent(InvalidModelConfigMessage(
        agentId: AgentDefinitions.displayNames[agentId] ?? agentId,
        configKey: llmConfig.key,
      ));
      throw InvalidModelConfigException(
          'The LLM configuration for $agentId is invalid.');
    }

    final fallbackEnabled = await isFallbackEnabled();
    if (!fallbackEnabled) {
      return buildLLMResources(llmConfig);
    }

    final candidates = await getFallbackCandidates(llmConfig);
    if (candidates.length <= 1) {
      return buildLLMResources(llmConfig);
    }

    return (
      client: FallbackLLMClient(candidates: candidates),
      modelConfig: candidates.first.modelConfig,
    );
  }

  /// Get photo suggestion cache
  static Future<Map<String, dynamic>> getPhotoSuggestionCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_keyPhotoSuggestionCache);
      if (jsonString == null) return {};
      return jsonDecode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      return {};
    }
  }

  /// Save photo suggestion cache
  static Future<void> savePhotoSuggestionCache(
      Map<String, dynamic> cache) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyPhotoSuggestionCache, jsonEncode(cache));
    } catch (e) {
      // ignore error
    }
  }

  /// Default avatar seed for DiceBear Notionists style.
  static const String defaultAvatarSeed = 'Felix';

  /// Legacy emoji avatar options — kept for migration detection only.
  static const List<String> avatarOptions = ['Felix'];

  /// Get stored user avatar. Returns null if not set.
  /// Automatically migrates legacy emoji avatars to DiceBear seeds.
  static Future<String?> getUserAvatar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final avatar = prefs.getString(_keyUserAvatar);
      if (avatar != null && _isLegacyEmoji(avatar)) {
        // Migrate: replace emoji with user's nickname as seed
        final userId = prefs.getString(_keyUserId);
        final seed =
            (userId != null && userId.isNotEmpty) ? userId : defaultAvatarSeed;
        await prefs.setString(_keyUserAvatar, seed);
        AvatarMediaService.precacheDiceBearAvatar(seed);
        return seed;
      }
      return avatar;
    } catch (e) {
      return null;
    }
  }

  /// Check if a stored avatar is a legacy emoji (not a DiceBear seed).
  static bool _isLegacyEmoji(String s) {
    if (s.isEmpty) return false;
    // Emoji strings are short and contain non-ASCII codepoints
    return s.runes.length <= 7 && s.runes.any((r) => r > 255);
  }

  /// Save user avatar selection and cache the SVG locally.
  static Future<void> saveUserAvatar(String avatar) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUserAvatar, avatar);
      AvatarMediaService.precacheDiceBearAvatar(avatar);
    } catch (e) {
      // ignore error
    }
  }

  // ----- Per-user workspace data root (app / custom folder / iCloud) -----

  /// Resolve data root for [userId]. Used at init so this user's workspace lives under this path.
  /// When [userId] is null, returns app dir (e.g. before login). Logs/DB are always in app dir.
  static Future<String> resolveDataRoot(String? userId) async {
    if (userId == null || userId.isEmpty) {
      final dir = await getApplicationDocumentsDirectory();
      return dir.path;
    }
    final prefs = await SharedPreferences.getInstance();
    final locationIndex = prefs.getInt(_keyStorageLocationPrefix + userId);
    final location = locationIndex != null
        ? StorageLocation
            .values[locationIndex.clamp(0, StorageLocation.values.length - 1)]
        : StorageLocation.app;

    switch (location) {
      case StorageLocation.app:
        final dir = await getApplicationDocumentsDirectory();
        return dir.path;

      case StorageLocation.custom:
        if (Platform.isIOS) {
          _logger.warning(
              'Custom device folder is not supported on iOS, falling back to app dir');
          final appDir = await getApplicationDocumentsDirectory();
          return appDir.path;
        }
        final path = prefs.getString(_keyCustomDataRootPathPrefix + userId);
        if (path != null && path.isNotEmpty) {
          final dir = Directory(path);
          if (await dir.exists()) {
            return path;
          }
          _logger.warning(
              'Custom data root no longer exists for user $userId: $path, falling back to app dir');
        }
        final appDir = await getApplicationDocumentsDirectory();
        return appDir.path;

      case StorageLocation.icloud:
        if (!Platform.isIOS) {
          _logger.warning(
              'iCloud is only supported on iOS, falling back to app dir');
          final dir = await getApplicationDocumentsDirectory();
          return dir.path;
        }
        try {
          final path = await _getICloudContainerPath();
          _logger.info('iCloud container path: $path');
          if (path != null && path.isNotEmpty) {
            // One-time migration: move data from container root to Documents/
            await migrateICloudToDocumentsIfNeeded(path);
            // iOS Files app only shows files inside the Documents/ subfolder
            // of the iCloud container. Root-level files are hidden.
            final documentsPath = '$path/Documents';
            final dir = Directory(documentsPath);
            if (!await dir.exists()) {
              await dir.create(recursive: true);
            }
            return documentsPath;
          }
        } catch (e, st) {
          _logger.warning('Failed to get iCloud path: $e', e, st);
        }
        _logger
            .warning('iCloud path resolution failed, falling back to app dir');
        final appDir = await getApplicationDocumentsDirectory();
        return appDir.path;
    }
  }

  /// Get storage location preference for [userId].
  static Future<StorageLocation> getWorkspaceStorageLocation(
      String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt(_keyStorageLocationPrefix + userId);
    if (index == null) return StorageLocation.app;
    return StorageLocation
        .values[index.clamp(0, StorageLocation.values.length - 1)];
  }

  /// Get custom data root path for [userId] if set; otherwise null.
  static Future<String?> getCustomDataRootPath(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyCustomDataRootPathPrefix + userId);
  }

  /// Set workspace storage to app (default) for [userId].
  static Future<void> setWorkspaceStorageToApp(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
        _keyStorageLocationPrefix + userId, StorageLocation.app.index);
  }

  /// Set workspace storage to custom directory for [userId]. [absolutePath] must be an existing directory path.
  static Future<void> setWorkspaceStorageToCustom(
      String userId, String absolutePath) async {
    if (Platform.isIOS) {
      throw UnsupportedError(
          'Custom device folder is not supported on iOS. Use app storage or iCloud.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCustomDataRootPathPrefix + userId, absolutePath);
    await prefs.setInt(
        _keyStorageLocationPrefix + userId, StorageLocation.custom.index);
  }

  /// Set workspace storage to iCloud for [userId] (iOS only). No-op on other platforms.
  static Future<void> setWorkspaceStorageToICloud(String userId) async {
    if (!Platform.isIOS) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
        _keyStorageLocationPrefix + userId, StorageLocation.icloud.index);
  }

  /// Whether automatic local snapshots are enabled for [userId].
  static Future<bool> isAutoBackupEnabled(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyAutoBackupEnabledPrefix + userId) ?? false;
  }

  static Future<void> setAutoBackupEnabled(String userId, bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyAutoBackupEnabledPrefix + userId, enabled);
  }

  /// Number of days to keep automatic backups for [userId].
  ///
  /// Returns `null` when the user explicitly chooses to keep automatic backups
  /// forever. Missing or invalid values fall back to 30 days.
  static Future<int?> getAutoBackupRetentionDays(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(_keyAutoBackupRetentionDaysPrefix + userId);
    if (value == autoBackupRetentionForever) return null;
    if (value == null || value <= 0) return defaultAutoBackupRetentionDays;
    return value;
  }

  static Future<void> setAutoBackupRetentionDays(
    String userId,
    int? days,
  ) async {
    if (days != null && days <= 0) {
      throw ArgumentError.value(days, 'days', 'must be positive or null');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _keyAutoBackupRetentionDaysPrefix + userId,
      days ?? autoBackupRetentionForever,
    );
  }

  /// Total size cap for automatic backups. Invalid values fall back to 2 GB.
  static Future<int> getAutoBackupMaxBytes(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(_keyAutoBackupMaxBytesPrefix + userId);
    if (value == null || value <= 0) return defaultAutoBackupMaxBytes;
    return value;
  }

  static Future<void> setAutoBackupMaxBytes(
    String userId,
    int bytes,
  ) async {
    if (bytes <= 0) {
      throw ArgumentError.value(bytes, 'bytes', 'must be positive');
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyAutoBackupMaxBytesPrefix + userId, bytes);
  }

  static Future<DateTime?> getLastAutoBackupAt(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_keyLastAutoBackupAtPrefix + userId);
    if (value == null || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static Future<String?> getLastAutoBackupFingerprint(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLastAutoBackupFingerprintPrefix + userId);
  }

  static Future<void> setLastAutoBackupMetadata(
    String userId, {
    required DateTime createdAt,
    required String fingerprint,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _keyLastAutoBackupAtPrefix + userId, createdAt.toIso8601String());
    await prefs.setString(
        _keyLastAutoBackupFingerprintPrefix + userId, fingerprint);
  }

  static Future<String?> getAndroidBackupTreeUri(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAndroidBackupTreeUriPrefix + userId);
  }

  static Future<String?> getAndroidBackupTreeName(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAndroidBackupTreeNamePrefix + userId);
  }

  static Future<void> setAndroidBackupTree({
    required String userId,
    required String treeUri,
    required String displayName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAndroidBackupTreeUriPrefix + userId, treeUri);
    await prefs.setString(
        _keyAndroidBackupTreeNamePrefix + userId, displayName);
  }

  static Future<void> clearAndroidBackupTree(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAndroidBackupTreeUriPrefix + userId);
    await prefs.remove(_keyAndroidBackupTreeNamePrefix + userId);
  }

  /// Whether iCloud storage is available (iOS with iCloud capability).
  static Future<bool> isICloudAvailable() async {
    if (!Platform.isIOS) return false;
    try {
      final path = await _getICloudContainerPath();
      return path != null && path.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Resolve the user-visible iCloud Documents folder, if available.
  static Future<String?> resolveICloudDocumentsPath() async {
    if (!Platform.isIOS) return null;
    final path = await _getICloudContainerPath();
    if (path == null || path.isEmpty) return null;
    final documentsPath = '$path/Documents';
    final dir = Directory(documentsPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return documentsPath;
  }

  static Future<String?> _getICloudContainerPath() async {
    try {
      final String? path =
          await _storageChannel.invokeMethod<String>('getICloudContainerPath');
      return path;
    } on PlatformException catch (e) {
      _logger.warning(
          'Platform error getting iCloud path: ${e.code} ${e.message}');
      return null;
    }
  }

  /// Migrate iCloud workspace from container root to Documents/ subfolder.
  ///
  /// Before this fix, data was stored at the iCloud container root, which is
  /// invisible in the iOS Files app. The correct location is container/Documents/.
  /// This runs once per user and is a no-op if already migrated or no old data exists.
  static Future<void> migrateICloudToDocumentsIfNeeded(
      String containerPath) async {
    const migrationFlag = 'icloud_documents_migration_done';
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(migrationFlag) == true) return;

    final documentsPath = '$containerPath/Documents';
    final oldDir = Directory(containerPath);
    final newDir = Directory(documentsPath);

    // Check if there's anything worth migrating at the root level
    // (skip system dirs like .Trash, tmp, etc.)
    final List<FileSystemEntity> rootEntities;
    try {
      rootEntities = await oldDir.list().where((e) {
        final name = e.path.split('/').last;
        return !name.startsWith('.') && name != 'Documents';
      }).toList();
    } catch (e) {
      _logger.warning('iCloud migration: failed to list root dir: $e');
      await prefs.setBool(migrationFlag, true);
      return;
    }

    if (rootEntities.isEmpty) {
      // Nothing to migrate
      await prefs.setBool(migrationFlag, true);
      return;
    }

    _logger.info(
        'iCloud migration: moving ${rootEntities.length} items to Documents/');

    if (!await newDir.exists()) {
      await newDir.create(recursive: true);
    }

    for (final entity in rootEntities) {
      final name = entity.path.split('/').last;
      final destination = '$documentsPath/$name';
      try {
        await entity.rename(destination);
        _logger.info('iCloud migration: moved $name');
      } catch (e) {
        _logger.warning('iCloud migration: failed to move $name: $e');
      }
    }

    await prefs.setBool(migrationFlag, true);
    _logger.info('iCloud migration: complete');
  }

  /// Clear all SharedPreferences data (used for account deletion).
  ///
  /// Settings are shared by all local accounts and are reset. The storage and
  /// backup locations of the other accounts stay, or their data would be lost
  /// from view.
  static Future<void> clearAllData({required String userId}) async {
    const perUserPrefixes = [
      _keyLatestSuperAgentHomeSessionIdPrefix,
      _keyMemexAgentNotificationPermissionPromptedPrefix,
      _keyStorageLocationPrefix,
      _keyCustomDataRootPathPrefix,
      _keyAutoBackupEnabledPrefix,
      _keyAutoBackupRetentionDaysPrefix,
      _keyAutoBackupMaxBytesPrefix,
      _keyLastAutoBackupAtPrefix,
      _keyLastAutoBackupFingerprintPrefix,
      _keyAndroidBackupTreeUriPrefix,
      _keyAndroidBackupTreeNamePrefix,
    ];
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().toList()) {
      final isOtherAccount = perUserPrefixes.any(
        (prefix) => key.startsWith(prefix) && key != '$prefix$userId',
      );
      if (isOtherAccount) continue;
      if (!await prefs.remove(key)) {
        throw StateError('Could not reset local settings');
      }
    }
    try {
      await SecretStorage.deleteAll();
    } catch (e) {
      _logger.warning('Failed to clear secure storage: $e');
    }
  }

  /// Check if user has given consent for LLM data sharing with a specific provider.
  static Future<bool> hasLLMConsent({String? providerType}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Check global consent first (legacy)
      if (prefs.getBool('llm_data_sharing_consent') == true &&
          providerType == null) {
        return true;
      }
      // Check per-provider consent
      if (providerType != null) {
        return prefs.getBool('llm_consent_$providerType') ?? false;
      }
      return prefs.getBool('llm_data_sharing_consent') ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Save LLM data sharing consent for a specific provider.
  static Future<void> saveLLMConsent(bool consent,
      {String? providerType}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('llm_data_sharing_consent', consent);
      if (providerType != null) {
        await prefs.setBool('llm_consent_$providerType', consent);
      }
    } catch (e) {
      _logger.warning('Failed to save LLM consent: $e');
    }
  }
}
