import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:memex/config/app_config.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/domain/models/settings_item.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/ui/settings/widgets/ai_service_setup_page.dart';
import 'package:memex/ui/settings/widgets/system_authorization_page.dart';
import 'package:memex/ui/settings/widgets/agent_config_list_page.dart';
import 'package:memex/ui/settings/widgets/settings_page.dart';
import 'package:memex/ui/settings/widgets/debug_settings_screen.dart';
import 'package:memex/ui/settings/widgets/data_storage_page.dart';
import 'package:memex/ui/settings/widgets/data_import_page.dart';
import 'package:memex/ui/settings/widgets/backup_restore_page.dart';
import 'package:memex/ui/settings/widgets/journal_reminder_settings_page.dart';
import 'package:memex/ui/settings/widgets/location_context_settings_page.dart';
import 'package:memex/ui/settings/widgets/experimental_lab_page.dart';
import 'package:memex/ui/lumen/view_models/lumen_pairing_viewmodel.dart';
import 'package:memex/ui/lumen/widgets/lumen_pairing_page.dart';
import 'package:memex/ui/todo/view_models/todo_shortcut_settings_viewmodel.dart';
import 'package:memex/ui/todo/widgets/active_assistant_settings_page.dart';
import 'package:memex/ui/todo/widgets/todo_shortcut_settings_page.dart';
import 'package:memex/ui/settings/view_models/data_import_viewmodel.dart';
import 'package:memex/ui/settings/view_models/persona_weekly_metrics_viewmodel.dart';
import 'package:memex/ui/settings/widgets/persona_weekly_metrics_page.dart';
import 'package:memex/ui/memory/view_models/memory_viewmodel.dart';
import 'package:memex/ui/memory/widgets/memory_screen.dart';
import 'package:memex/ui/character/view_models/character_viewmodel.dart';
import 'package:memex/ui/character/widgets/character_config_screen.dart';
import 'package:memex/utils/user_storage.dart';

/// Settings registry. Maintains a static list of all searchable settings items.
/// Organized by feature module, extensible for new entries.
class SettingsRegistry {
  SettingsRegistry._();

  /// All registered settings items for the current runtime environment.
  /// Uses getters so l10n strings resolve to the current locale at access time.
  static List<SettingsItem> get allItems => itemsForEnvironment(
        isAndroid: Platform.isAndroid,
        isDev: AppFlavor.isDev,
        enableMemexModelService: AppConfig.enableMemexModelService,
      );

  /// Returns all registered settings items for the given environment flags.
  @visibleForTesting
  static List<SettingsItem> itemsForEnvironment({
    required bool isAndroid,
    required bool isDev,
    required bool enableMemexModelService,
  }) =>
      [
        ..._personalCenterItems(
          enableMemexModelService: enableMemexModelService,
        ),
        ..._settingsPageItems(
          isAndroid: isAndroid,
          isDev: isDev,
        ),
      ];

  // ---------------------------------------------------------------------------
  // PersonalCenterScreen level items
  // ---------------------------------------------------------------------------

  static List<SettingsItem> _personalCenterItems({
    required bool enableMemexModelService,
  }) =>
      [
        SettingsItem(
          id: 'system_authorization',
          titleGetter: () => UserStorage.l10n.systemAuthorization,
          descriptionGetter: () => UserStorage.l10n.systemAuthorization,
          keywords: const [
            'permissões',
            'permissão',
            'autorização',
            'notificações',
            'fotos',
            'galeria',
            'microfone',
            'localização',
            'saúde',
            'atividade física',
            'passos',
            'permission',
            'permissions',
            'authorization',
            'notification',
            'photos',
            'microphone',
            'location',
            'health',
            'fitness',
          ],
          icon: Icons.security_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const SystemAuthorizationPage(),
          ),
          parentPathGetter: () => [UserStorage.l10n.personalCenter],
        ),
        if (enableMemexModelService)
          SettingsItem(
            id: 'ai_service',
            titleGetter: () => UserStorage.l10n.aiService,
            descriptionGetter: () =>
                UserStorage.l10n.aiServiceSettingsDescription,
            keywords: const [
              'serviço de ia',
              'pago',
              'pagamento',
              'recarga',
              'saldo',
              'assinatura',
              'serviço de modelos memex',
              'ai service',
              'memex model service',
              'paid',
              'payment',
              'top up',
              'balance',
              'subscription',
            ],
            icon: Icons.auto_awesome_rounded,
            navigationTarget: NavigationTarget(
              pageBuilder: (_) => const AiServiceSetupPage(),
            ),
            parentPathGetter: () => [UserStorage.l10n.personalCenter],
          ),
        SettingsItem(
          id: 'model_config',
          titleGetter: () => UserStorage.l10n.aiModelHubTitle,
          descriptionGetter: () => UserStorage.l10n.aiModelHubSubtitle,
          keywords: const [
            'modelo',
            'modelos',
            'modelos de ia',
            'chave de api',
            'configuração',
            'provedor',
            'modelo de visão',
            'modelo de texto',
            'fallback',
            'prioridade',
            'api',
            'llm',
            'token',
            'model',
            'models',
            'api key',
            'endpoint',
            'vision model',
            'text model',
            'media model',
            'openai',
            'claude',
            'gemini',
            'provider',
          ],
          icon: Icons.auto_awesome_rounded,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const AiServiceSetupPage(),
          ),
          parentPathGetter: () => [UserStorage.l10n.personalCenter],
        ),
        SettingsItem(
          id: 'experimental_lab',
          titleGetter: () => UserStorage.l10n.experimentalLab,
          descriptionGetter: () => UserStorage.l10n.experimentalLabDescription,
          keywords: const [
            'laboratório',
            'experimental',
            'experimentos',
            'beta',
            'testes',
            'prévia',
            'lab',
            'labs',
            'preview',
          ],
          icon: Icons.science_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (context) =>
                ExperimentalLabPage(router: context.read<MemexRouter>()),
          ),
          parentPathGetter: () => [UserStorage.l10n.personalCenter],
        ),
        SettingsItem(
          id: 'memory',
          titleGetter: () => UserStorage.l10n.memoryTitle,
          descriptionGetter: () => UserStorage.l10n.memoryTitle,
          keywords: const [
            'memória',
            'lembrar',
            'informações pessoais',
            'preferências',
            'perfil',
            'hábitos',
            'interesses',
            'memory',
            'remember',
            'personal info',
            'preferences',
            'profile',
            'habit',
            'interest',
          ],
          icon: Icons.memory,
          navigationTarget: NavigationTarget(
            pageBuilder: (context) {
              final vm = MemoryViewModel(router: context.read<MemexRouter>());
              vm.loadMemory();
              return MemoryScreen(viewModel: vm);
            },
          ),
          parentPathGetter: () => [UserStorage.l10n.personalCenter],
        ),
        SettingsItem(
          id: 'character_config',
          titleGetter: () => UserStorage.l10n.aiCharacterConfig,
          descriptionGetter: () => UserStorage.l10n.configureAiCharacter,
          keywords: const [
            'personagem',
            'personagens',
            'persona',
            'personalidade',
            'avatar',
            'estilo de comentário',
            'tom',
            'assistente virtual',
            'character',
            'personality',
            'ai character',
            'tone',
            'style',
          ],
          icon: Icons.psychology,
          navigationTarget: NavigationTarget(
            pageBuilder: (context) {
              final vm =
                  CharacterViewModel(router: context.read<MemexRouter>());
              vm.loadCharacters();
              return CharacterConfigScreen(viewModel: vm);
            },
          ),
          parentPathGetter: () => [UserStorage.l10n.personalCenter],
        ),
        SettingsItem(
          id: 'settings',
          titleGetter: () => UserStorage.l10n.settings,
          descriptionGetter: () => UserStorage.l10n.settings,
          keywords: const [
            'configurações',
            'geral',
            'preferências',
            'opções',
            'ajustes',
            'settings',
            'general',
            'preferences',
            'options',
            'config',
          ],
          icon: Icons.settings_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const SettingsPage(),
          ),
          parentPathGetter: () => [UserStorage.l10n.personalCenter],
        ),
        SettingsItem(
          id: 'debug',
          titleGetter: () => 'Debug',
          descriptionGetter: () => 'Debug',
          keywords: const [
            'depuração',
            'desenvolvedor',
            'logs',
            'reconstruir índice',
            'limpar dados',
            'reprocessar',
            'índice de busca',
            'sair',
            'debug',
            'developer',
            'rebuild index',
            'clear data',
            'reprocess',
            'logout',
          ],
          icon: Icons.bug_report_outlined,
          navigationTarget: const NavigationTarget(
            pageBuilder: DebugSettingsScreen.fromContext,
          ),
          parentPathGetter: () => [UserStorage.l10n.personalCenter],
        ),
        SettingsItem(
          id: 'debug.agent_config',
          titleGetter: () => UserStorage.l10n.agentConfig,
          descriptionGetter: () => UserStorage.l10n.agentConfiguration,
          keywords: const [
            'agente',
            'agentes',
            'configuração de agentes',
            'modelo do agente',
            'super agente',
            'comentários',
            'conversa',
            'companhia',
            'resumo de memória',
            'agent',
            'agent config',
            'agent model',
            'super agent',
            'comment',
            'chat',
            'companion',
            'memory summary',
            'debug',
          ],
          icon: Icons.people_outline,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const AgentConfigListPage(),
          ),
          parentPathGetter: () => [UserStorage.l10n.personalCenter, 'Debug'],
        ),
      ];

  // ---------------------------------------------------------------------------
  // SettingsPage level items
  // ---------------------------------------------------------------------------

  static List<SettingsItem> _settingsPageItems({
    required bool isAndroid,
    required bool isDev,
  }) =>
      [
        if (isAndroid)
          SettingsItem(
            id: 'chat_bubble',
            titleGetter: () => UserStorage.l10n.chatBubbleTitle,
            descriptionGetter: () => UserStorage.l10n.chatBubbleDescription,
            keywords: const [
              'bolha',
              'chat flutuante',
              'sobreposição',
              'atalho flutuante',
              'bubble',
              'floating chat',
              'overlay',
            ],
            icon: Icons.chat_bubble_outline,
            navigationTarget: NavigationTarget(
                pageBuilder: (_) =>
                    const SettingsPage(section: SettingsSection.general)),
            parentPathGetter: () => [UserStorage.l10n.settings],
          ),
        SettingsItem(
          id: 'settings.persona_discussion',
          titleGetter: () => UserStorage.l10n.personaDiscussionSettingTitle,
          descriptionGetter: () => UserStorage.l10n.personaDiscussionTokensNote,
          keywords: const [
            'debate',
            'debate entre personas',
            'personas',
            'conversa coletiva',
            'falas extras',
            'tokens',
            'uma chamada por mensagem',
            'chat',
            'persona discussion',
            'discussion',
            'extra turns',
            'group chat',
            'multi-persona',
            'one call per message',
          ],
          icon: Icons.forum_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.personas),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.persona_voice_pilot',
          titleGetter: () => UserStorage.l10n.personaVoicePilotTitle,
          descriptionGetter: () =>
              UserStorage.l10n.personaVoicePilotDescription,
          keywords: const [
            'piloto',
            'vozes',
            'vozes das personas',
            'persona',
            'personas',
            'tom direto',
            'f21',
            'reversível',
            'pilot',
            'voice',
            'voices',
            'persona voices',
            'direct tone',
            'reversible',
          ],
          icon: Icons.record_voice_over_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.personas),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.language',
          titleGetter: () => UserStorage.l10n.languageSettings,
          descriptionGetter: () => UserStorage.l10n.languageSettingsDesc,
          keywords: const [
            'idioma',
            'língua',
            'português',
            'inglês',
            'trocar idioma',
            'language',
            'portuguese',
            'english',
            'locale',
            'switch language',
            'i18n',
          ],
          icon: Icons.language,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.general),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.journal_reminder',
          titleGetter: () => UserStorage.l10n.journalReminderTitle,
          descriptionGetter: () => UserStorage.l10n.journalReminderDescription,
          keywords: const [
            'diário',
            'lembrete',
            'lembrete diário',
            'notificação',
            'horário',
            'escrever',
            'journal',
            'reminder',
            'daily',
            'notification',
            'schedule',
            'prompt',
          ],
          icon: Icons.notifications_active_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const JournalReminderSettingsPage(),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.todo_shortcuts',
          titleGetter: () => UserStorage.l10n.todoShortcutsTitle,
          descriptionGetter: () => UserStorage.l10n.todoShortcutsDescription,
          keywords: const [
            'tarefas',
            'atalhos',
            'lembrete',
            'fuso horário',
            'todo',
            'tasks',
            'reminder',
            'shortcut',
            'shortcuts',
          ],
          icon: Icons.event_note_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => TodoShortcutSettingsPage(
              viewModel: TodoShortcutSettingsViewModel(router: MemexRouter()),
            ),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.active_assistant',
          titleGetter: () => UserStorage.l10n.activeAssistantSettingsTitle,
          descriptionGetter: () =>
              UserStorage.l10n.activeAssistantSettingsDescription,
          keywords: const [
            'assistente',
            'ativo',
            'resumo',
            'paradas',
            'persona',
            'sugestões',
            'lembrete',
            'assistant',
            'active',
            'briefing',
            'stalled',
            'suggestions',
            'reminder',
          ],
          icon: Icons.assistant_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const ActiveAssistantSettingsPage(),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.persona_weekly_metrics',
          titleGetter: () => UserStorage.l10n.personaWeeklyMetricsTitle,
          descriptionGetter: () =>
              UserStorage.l10n.personaWeeklyMetricsSubtitle,
          keywords: const [
            'métricas',
            'semanal',
            'persona',
            'relevância',
            'lembretes',
            'markdown',
            'baseline',
            'metrics',
            'weekly',
            'relevance',
            'reminders',
            'report',
          ],
          icon: Icons.analytics_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => PersonaWeeklyMetricsPage(
              viewModel: PersonaWeeklyMetricsViewModel(router: MemexRouter()),
            ),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.lumen_pairing',
          titleGetter: () => UserStorage.l10n.lumenPairingTitle,
          descriptionGetter: () => UserStorage.l10n.lumenPairingSubtitle,
          keywords: const [
            'lumen',
            'computador',
            'pareamento',
            'sincronizar',
            'código qr',
            'desktop',
            'pc',
            'pair',
            'pairing',
            'qr',
            'sync',
          ],
          icon: Icons.devices_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => LumenPairingPage(
              viewModel: LumenPairingViewModel(router: MemexRouter()),
            ),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.data_import',
          titleGetter: () => UserStorage.l10n.dataImportTitle,
          descriptionGetter: () =>
              UserStorage.l10n.dataImportSettingsDescription,
          keywords: const [
            'importar',
            'importação',
            'arquivos',
            'arquivo zip',
            'base de conhecimento',
            'recursos',
            'import',
            'files',
            'zip',
            'archive',
            'knowledge base',
            'resources',
          ],
          icon: Icons.upload_file_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => DataImportPage(
              viewModel: DataImportViewModel(router: MemexRouter()),
            ),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        if (isAndroid && !isDev)
          SettingsItem(
            id: 'settings.early_updates',
            titleGetter: () => UserStorage.l10n.earlyUpdateSettingsTitle,
            descriptionGetter: () => UserStorage.l10n.earlyUpdateSettingsDesc,
            keywords: const [
              'atualização',
              'atualizações',
              'atualização automática',
              'pré-lançamento',
              'versão antecipada',
              'baixar',
              'instalar',
              'update',
              'updates',
              'auto update',
              'early',
              'pre-release',
              'prerelease',
              'apk',
              'github',
              'wifi',
              'download',
              'install',
            ],
            icon: Icons.system_update_alt,
            navigationTarget: NavigationTarget(
              pageBuilder: (_) =>
                  const SettingsPage(section: SettingsSection.general),
            ),
            parentPathGetter: () => [
              UserStorage.l10n.personalCenter,
              UserStorage.l10n.settings,
            ],
          ),
        SettingsItem(
          id: 'settings.show_insight',
          titleGetter: () => UserStorage.l10n.showInsightTextTitle,
          descriptionGetter: () => UserStorage.l10n.showInsightTextDesc,
          keywords: const [
            'insight',
            'texto',
            'mostrar',
            'ocultar',
            'detalhes do cartão',
            'linha do tempo',
            'text',
            'show',
            'hide',
            'card text',
            'card detail',
            'timeline',
          ],
          icon: Icons.lightbulb_outline,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.journal),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.link_preview',
          titleGetter: () => UserStorage.l10n.linkPreviewTitle,
          descriptionGetter: () => UserStorage.l10n.linkPreviewDesc,
          keywords: const [
            'prévia',
            'prévia de links',
            'links',
            'endereço',
            'título da página',
            'privacidade',
            'link preview',
            'preview',
            'link',
            'url',
            'website',
            'privacy',
          ],
          icon: Icons.link,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.privacy),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.semantic_search',
          titleGetter: () => UserStorage.l10n.semanticSearchTitle,
          descriptionGetter: () => UserStorage.l10n.semanticSearchDescription,
          keywords: const [
            'busca semântica',
            'semântica',
            'significado',
            'busca por significado',
            'modelo local',
            'pesquisa',
            'semantic search',
            'semantic',
            'meaning',
            'embedding',
            'embeddings',
            'local model',
            'search',
          ],
          icon: Icons.manage_search,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.privacy),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.local_speech_to_text',
          titleGetter: () => UserStorage.l10n.useLocalSpeechToTextTitle,
          descriptionGetter: () => UserStorage.l10n.useLocalSpeechToTextDesc,
          keywords: const [
            'whisper',
            'transcrição',
            'transcrição local',
            'transcrição no aparelho',
            'áudio',
            'voz',
            'microfone',
            'ditado',
            'fala',
            'speech to text',
            'stt',
            'local transcription',
            'transcription',
            'audio',
            'voice',
            'on-device',
            'offline',
          ],
          icon: Icons.mic_none,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.voice),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.character_comment',
          titleGetter: () => UserStorage.l10n.enableCharacterCommentTitle,
          descriptionGetter: () => UserStorage.l10n.enableCharacterCommentDesc,
          keywords: const [
            'comentário',
            'comentários',
            'comentário de personagem',
            'reação',
            'feedback',
            'detalhes do cartão',
            'comment',
            'character comment',
            'reaction',
            'card detail',
            'card comment',
            'toggle',
          ],
          icon: Icons.chat_bubble_outline,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.personas),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.max_comment_characters',
          titleGetter: () => UserStorage.l10n.maxCommentCharactersTitle,
          descriptionGetter: () => UserStorage.l10n.maxCommentCharactersDesc,
          keywords: const [
            'quantidade de comentários',
            'número de personagens',
            'máximo de personagens',
            'limite de comentários',
            'quantos personagens',
            'max characters',
            'comment count',
            'number of characters',
            'how many',
            'card detail',
          ],
          icon: Icons.groups_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.personas),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.data_storage',
          titleGetter: () => UserStorage.l10n.dataStorage,
          descriptionGetter: () => UserStorage.l10n.dataStorageDescriptionIOS,
          keywords: const [
            'armazenamento',
            'dados',
            'caminho',
            'local de armazenamento',
            'arquivos',
            'espaço',
            'migrar',
            'storage',
            'data',
            'path',
            'icloud',
            'location',
            'file',
            'space',
            'migrate',
          ],
          icon: Icons.folder_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const DataStoragePage(),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.location_context',
          titleGetter: () => UserStorage.l10n.location,
          descriptionGetter: () => UserStorage.l10n.locationContextDescription,
          keywords: const [
            'localização',
            'posição',
            'local atual',
            'geocodificação',
            'cidade',
            'bairro',
            'mapa',
            'location',
            'current location',
            'geocoding',
            'reverse geocoding',
            'openstreetmap',
            'osm',
            'gps',
            'city',
            'neighborhood',
          ],
          icon: Icons.my_location_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const LocationContextSettingsPage(),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.backup_restore',
          titleGetter: () => UserStorage.l10n.backupAndRestore,
          descriptionGetter: () => UserStorage.l10n.backupDescription,
          keywords: const [
            'backup',
            'cópia de segurança',
            'restauração',
            'restaurar',
            'backup automático',
            'instantâneo',
            'ponto de restauração',
            'exportar',
            'importar',
            'migração',
            'trocar de celular',
            'sincronizar',
            'restore',
            'automatic backup',
            'snapshot',
            'restore point',
            'export',
            'import',
            'migrate',
            'sync',
            'transfer',
          ],
          icon: Icons.backup_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) => const BackupRestorePage(),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
        SettingsItem(
          id: 'settings.privacy_policy',
          titleGetter: () => UserStorage.l10n.privacyPolicy,
          descriptionGetter: () => UserStorage.l10n.privacyPolicyDesc,
          keywords: const [
            'privacidade',
            'política de privacidade',
            'termos',
            'contrato',
            'segurança de dados',
            'privacy',
            'policy',
            'terms',
            'agreement',
            'data safety',
          ],
          icon: Icons.privacy_tip_outlined,
          navigationTarget: NavigationTarget(
            pageBuilder: (_) =>
                const SettingsPage(section: SettingsSection.general),
          ),
          parentPathGetter: () => [
            UserStorage.l10n.personalCenter,
            UserStorage.l10n.settings,
          ],
        ),
      ];
}
