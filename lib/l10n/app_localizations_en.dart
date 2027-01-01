// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get preparingSelectedPhotos => 'Preparing photos…';

  @override
  String get selectedPhotosPreparationFailed =>
      'Could not prepare photos. Retry or remove the marked photos.';

  @override
  String get timesLabel => 'Times';

  @override
  String modelSetAsDefault(Object modelId) {
    return 'Set $modelId as default model';
  }

  @override
  String get retry => 'Retry';

  @override
  String get unknownModel => 'Unknown model';

  @override
  String get notSet => 'Not set';

  @override
  String get confirmClear => 'Confirm clear';

  @override
  String get confirmClearTokenMessage =>
      'Clear current user? You will need to enter user ID again.';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get tokenCleared => 'User cleared';

  @override
  String get selectDateRangeOptional => 'Select date range (optional):';

  @override
  String get startDate => 'Start date';

  @override
  String get endDate => 'End date';

  @override
  String get select => 'Select';

  @override
  String get processLimitOptional => 'Process limit (optional)';

  @override
  String get leaveEmptyForAll => 'Leave empty to process all';

  @override
  String get startProcessing => 'Start processing';

  @override
  String get userIdNotFound => 'User ID not found';

  @override
  String createTaskFailed(Object error) {
    return 'Failed to create task: $error';
  }

  @override
  String get reprocessCards => 'Reprocess cards';

  @override
  String get reprocessCardsTaskCreated =>
      'Reprocess request queued in Super Agent';

  @override
  String get reprocessCardsDownstreamMode => 'Scope';

  @override
  String get reprocessCardsCardOnly => 'Cards only';

  @override
  String get reprocessCardsCardOnlyDesc =>
      'Ask Super Agent to review and regenerate the selected timeline cards.';

  @override
  String get reprocessCardsRerunDownstream => 'Cards and related follow-ups';

  @override
  String get reprocessCardsRerunDownstreamDesc =>
      'Ask Super Agent to also consider related PKM and insight updates when needed.';

  @override
  String get reanalyzeMediaAssets => 'Re-read media attachments';

  @override
  String get reanalyzeMediaAssetsDesc =>
      'Ask Super Agent to inspect attached media again when regenerating cards.';

  @override
  String get regenerateComments => 'Regenerate comments';

  @override
  String get regenerateCommentsTaskCreated =>
      'Regenerate comments task created, running in background';

  @override
  String get rebuildSearchIndex => 'Rebuild search index';

  @override
  String get rebuildSearchIndexSuccess => 'Search index rebuilt successfully';

  @override
  String get rebuildSearchIndexFailed => 'Failed to rebuild search index';

  @override
  String get clearData => 'Clear data';

  @override
  String get confirmClearDataMessage => 'Clear data?';

  @override
  String get confirmClearDataDeletesWorkspaceMessage =>
      'All local workspace data for the current user will be deleted, including cards, media, knowledge files, insights, memory, chat history, and system state.\n\nThis action cannot be undone!';

  @override
  String get clearFailedAgentContexts => 'Clear failed conversation context';

  @override
  String get confirmClearFailedAgentContextsMessage =>
      'Clear the saved conversation context for Insight and Schedule agents? This is useful after changing models when previous agent messages are no longer compatible. Facts, cards, knowledge, memories, and model settings will not be deleted.';

  @override
  String failedAgentContextsCleared(Object count) {
    return 'Cleared $count saved conversation context(s)';
  }

  @override
  String clearFailedAgentContextsFailed(Object error) {
    return 'Failed to clear conversation context: $error';
  }

  @override
  String get cloneToTestUser => 'Clone to test user';

  @override
  String get confirmCloneToTestUserMessage =>
      'Copy the current workspace into a new local test user and switch to it. Agent runtime state is not copied. Your current user data will not be modified.';

  @override
  String get testUserIdLabel => 'Test user ID';

  @override
  String get testUserIdHelper => 'Use letters, numbers, hyphen, or underscore.';

  @override
  String get testUserIdInvalid =>
      'Use only letters, numbers, hyphen, or underscore.';

  @override
  String get overwriteExistingTestUser =>
      'Replace existing test user with the same ID';

  @override
  String testUserCloneSuccess(Object userId) {
    return 'Switched to test user $userId';
  }

  @override
  String testUserCloneFailed(Object error) {
    return 'Failed to clone test user: $error';
  }

  @override
  String get dataClearedSuccess => 'Data cleared successfully';

  @override
  String clearDataFailed(Object error) {
    return 'Failed to clear data: $error';
  }

  @override
  String get personalCenter => 'Personal center';

  @override
  String get viewLogs => 'View logs';

  @override
  String get systemAuthorization => 'System authorization';

  @override
  String get aiCharacterConfig => 'AI character config';

  @override
  String get modelConfig => 'Model config';

  @override
  String get agentConfig => 'Agent config';

  @override
  String get experimentalLab => 'Labs';

  @override
  String get experimentalLabDescription =>
      'Experimental features that may change or move later.';

  @override
  String get modelUsageStats => 'Model usage stats';

  @override
  String get asyncTaskList => 'Async task list';

  @override
  String get clearLocalToken => 'Clear user';

  @override
  String get insightCardTemplates => 'Insight card templates';

  @override
  String get timelineCardTemplates => 'Timeline card templates';

  @override
  String get logViewer => 'Log viewer';

  @override
  String get autoRefresh => 'Auto refresh';

  @override
  String get lineCount => 'Line count: ';

  @override
  String get all => 'All';

  @override
  String get schedule => 'Schedule';

  @override
  String loadStatsFailed(Object error) {
    return 'Failed to load stats: $error';
  }

  @override
  String get overview => 'Overview';

  @override
  String get daily => 'Daily';

  @override
  String get modelStatsByAgent => 'By agent';

  @override
  String get detail => 'Detail';

  @override
  String get date => 'Date';

  @override
  String get agent => 'Agent';

  @override
  String get noData => 'No data';

  @override
  String get totalCalls => 'Total calls';

  @override
  String get calls => 'Calls';

  @override
  String callsCount(Object count) {
    return '$count calls';
  }

  @override
  String get selectDateRange => 'Select date range';

  @override
  String get totalTokens => 'Total tokens';

  @override
  String get cacheRate => 'Cache rate';

  @override
  String get promptTokens => 'Prompt tokens';

  @override
  String get completionTokens => 'Completion tokens';

  @override
  String get cachedTokens => 'Cached tokens';

  @override
  String get thoughtTokens => 'Thought tokens';

  @override
  String get prompt => 'Prompt';

  @override
  String get completion => 'Completion';

  @override
  String get cached => 'Cached';

  @override
  String get thought => 'Thought';

  @override
  String get model => 'Model';

  @override
  String get scene => 'Scene';

  @override
  String get sceneId => 'Scene ID';

  @override
  String get tokenUsage => 'Token usage';

  @override
  String get handler => 'Handler';

  @override
  String get modelBreakdown => 'Model breakdown';

  @override
  String get callDetails => 'Call details';

  @override
  String recordDetailsTitle(Object scene) {
    return 'Record details: $scene';
  }

  @override
  String saveLlmConfigFailed(Object error) {
    return 'Failed to save LLM config: $error';
  }

  @override
  String get webHtmlPreviewUnavailable =>
      'HTML preview is not available on web. Please view on mobile.';

  @override
  String saveUserInfoFailed(Object error) {
    return 'Failed to save user info: $error';
  }

  @override
  String get totalEstimatedCost => 'Total estimated cost';

  @override
  String get close => 'Close';

  @override
  String get totalTokenConsumption => 'Total token consumption';

  @override
  String get dataLoadFailedRetry => 'Data load failed, please retry later.';

  @override
  String get timelineLoadFailedRetry =>
      'Timeline load failed, please retry later.';

  @override
  String get newPerspective => 'New perspective';

  @override
  String get startPoint => 'Start';

  @override
  String get endPoint => 'End';

  @override
  String get originalInput => 'Original input';

  @override
  String get referenceContent => 'Reference content';

  @override
  String referenceWithTitle(Object title) {
    return 'Reference: $title';
  }

  @override
  String get actionCenterTitle => 'Pending actions';

  @override
  String get noPendingActions => 'No pending actions';

  @override
  String get clarificationNeeded => 'Segunda Mente wants to confirm';

  @override
  String get clarificationTextHint => 'Type a short answer';

  @override
  String get clarificationTextRequired => 'Add a short answer first';

  @override
  String get clarificationAnswered => 'Answered';

  @override
  String clarificationAnswerPrefix(Object answer) {
    return 'Answer: $answer';
  }

  @override
  String get answerSaved => 'Answer saved';

  @override
  String get clarificationOtherAnswer => 'Manual input';

  @override
  String get clarificationNotSure => 'Not sure / prefer not to say';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get footprintMap => 'Footprint map';

  @override
  String get waypointPlaces => 'Waypoint places';

  @override
  String get unknownPlace => 'Unknown place';

  @override
  String get releaseToSend => 'Release to send';

  @override
  String get selectFromAlbum => 'Select from album';

  @override
  String get clipboardPreviewTitle => 'New clipboard';

  @override
  String get clipboardPreviewImageTitle => 'Clipboard image';

  @override
  String get clipboardPreviewImageDescription => 'Image ready to add';

  @override
  String get clipboardPreviewUnprocessed => 'Not pasted yet';

  @override
  String get clipboardPreviewPasteToInput => 'Paste to input';

  @override
  String get clipboardPreviewAddImageToInput => 'Add image';

  @override
  String get clipboardPreviewImageFailed => 'Couldn\'t read clipboard image';

  @override
  String get playing => 'Playing...';

  @override
  String get sendLabel => 'Send';

  @override
  String attachedImagesMessage(Object count) {
    return 'Sent $count image(s)';
  }

  @override
  String attachedFilesMessage(Object count) {
    return 'Sent $count file(s)';
  }

  @override
  String knowledgeItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get knowledgeSourceLink => 'source';

  @override
  String get noTaskData => 'No task data';

  @override
  String createdAtDate(Object date) {
    return 'Created: $date';
  }

  @override
  String updatedAtDate(Object date) {
    return 'Updated: $date';
  }

  @override
  String durationLabel(Object duration) {
    return 'Duration: $duration';
  }

  @override
  String retryCount(Object count) {
    return 'Retry: $count';
  }

  @override
  String get loadDetailFailedRetry => 'Load detail failed, please retry later.';

  @override
  String get loadFailed => 'Load failed';

  @override
  String loadHistoryFailed(Object error) {
    return 'Failed to load history: $error';
  }

  @override
  String get reload => 'Reload';

  @override
  String get aiInsightDetail => 'Insight Detail';

  @override
  String relatedRecordsCount(Object count) {
    return 'Related records ($count)';
  }

  @override
  String get noRelatedRecords => 'No related records';

  @override
  String get useFingerprintToUnlock => 'Use fingerprint to unlock';

  @override
  String get locked => 'Locked';

  @override
  String get memexLocked => 'Segunda Mente is locked';

  @override
  String get calendarShortSun => 'Sun';

  @override
  String get calendarShortMon => 'Mon';

  @override
  String get calendarShortTue => 'Tue';

  @override
  String get calendarShortWed => 'Wed';

  @override
  String get calendarShortThu => 'Thu';

  @override
  String get calendarShortFri => 'Fri';

  @override
  String get calendarShortSat => 'Sat';

  @override
  String get calendarPreviousMonth => 'Previous month';

  @override
  String get calendarNextMonth => 'Next month';

  @override
  String get calendarOnThisDay => 'On this day';

  @override
  String calendarYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count years ago',
      one: '1 year ago',
    );
    return '$_temp0';
  }

  @override
  String noRecordsOnDate(Object date) {
    return 'No records on $date';
  }

  @override
  String get footprintPath => 'Footprint path';

  @override
  String get lifeCompositionTable => 'Life composition';

  @override
  String get emotionReframe => 'Emotion reframe';

  @override
  String get chronicleOfThings => 'Chronicle of things';

  @override
  String get goalProgress => 'Goal progress';

  @override
  String get trendChart => 'Trend chart';

  @override
  String get comparisonChart => 'Comparison chart';

  @override
  String get todayTimeFlow => 'Today\'s time flow';

  @override
  String get aiInputHint =>
      'Whether it\'s memories or the present, I\'m here...';

  @override
  String get contentNoticeCaption =>
      'Do not record client data, accounts or bank documents.';

  @override
  String get contentNoticeSettingsDesc =>
      'This app is a personal diary. Do not type or import sensitive work or bank content.';

  @override
  String get refreshSuperAgentStateTooltip =>
      'Clear Segunda Mente Agent context';

  @override
  String get refreshSuperAgentStateTitle =>
      'Clear Segunda Mente Agent history context?';

  @override
  String get refreshSuperAgentStateMessage =>
      'The visible chat history will stay, but Segunda Mente Agent\'s historical runtime context will be cleared and future replies will start from a fresh context. Persistent memory, knowledge base files, cards, and other saved data are not affected. Use this when Segunda Mente Agent keeps behaving abnormally. Continue?';

  @override
  String get refreshSuperAgentStateActiveRunMessage =>
      'Wait until the current Segunda Mente Agent message finishes before clearing context.';

  @override
  String get refreshSuperAgentStateSuccess =>
      'Segunda Mente Agent context cleared';

  @override
  String refreshSuperAgentStateFailed(Object error) {
    return 'Failed to clear Segunda Mente Agent context: $error';
  }

  @override
  String get nothingHere => 'Nothing here yet';

  @override
  String get nothingHereHint =>
      'Tap the button below to create your first card';

  @override
  String get agentProcessing => 'AI is processing...';

  @override
  String get keepAppOpen => 'Don\'t close the app';

  @override
  String get processingEllipsis => 'Processing...';

  @override
  String get agentBackgroundTitle => 'Segunda Mente Agent';

  @override
  String get agentBackgroundPausedTitle => 'Segunda Mente Agent paused';

  @override
  String get agentBackgroundNeedsAttentionTitle =>
      'Segunda Mente Agent needs attention';

  @override
  String get agentBackgroundStageIdle => 'Idle';

  @override
  String get agentBackgroundStageProcessing => 'Processing';

  @override
  String get agentBackgroundStageQueued => 'Queued';

  @override
  String get agentBackgroundStageRetrying => 'Waiting to retry';

  @override
  String get agentBackgroundStagePaused => 'Paused';

  @override
  String get agentBackgroundStageCompleted => 'Completed';

  @override
  String get agentBackgroundStageNeedsAttention => 'Needs attention';

  @override
  String get agentBackgroundStageAnalyzingMedia => 'Analyzing media';

  @override
  String get agentBackgroundStageGeneratingCard => 'Generating card';

  @override
  String get agentBackgroundStageUpdatingKnowledge => 'Updating knowledge';

  @override
  String get agentBackgroundStagePreparingComment => 'Preparing comment';

  @override
  String get agentBackgroundStageRoutingFollowUps => 'Routing follow-ups';

  @override
  String agentBackgroundTaskSummary(
      Object running, Object pending, Object retrying) {
    return 'Running $running, Pending $pending, Retry $retrying';
  }

  @override
  String agentBackgroundTaskDetail(Object count) {
    return 'Processing $count queued task(s).';
  }

  @override
  String get agentBackgroundNoTasks => 'No background tasks.';

  @override
  String get agentBackgroundStarting => 'Processing is starting.';

  @override
  String get agentBackgroundCompletedDetail => 'All background tasks finished.';

  @override
  String get agentBackgroundFailedDetail => 'Processing stopped with an error.';

  @override
  String get agentBackgroundPausedDetail =>
      'Processing is paused and will continue later.';

  @override
  String get agentBackgroundQueuedDetail =>
      'Waiting for the next processing step.';

  @override
  String get agentBackgroundRetryingDetail =>
      'The current step will retry automatically.';

  @override
  String get agentBackgroundAnalyzeMediaDetail =>
      'Reading attachments and local context.';

  @override
  String get agentBackgroundGeneratingCardDetail =>
      'Turning the record into a timeline card.';

  @override
  String get agentBackgroundUpdatingKnowledgeDetail =>
      'Updating local knowledge and memory.';

  @override
  String get agentBackgroundPreparingCommentDetail =>
      'Preparing an assistant follow-up.';

  @override
  String get agentBackgroundRoutingFollowUpsDetail =>
      'Checking follow-up actions for this card.';

  @override
  String agentBackgroundPausedStatus(Object summary) {
    return 'Paused - $summary';
  }

  @override
  String agentBackgroundNeedsAttentionStatus(Object summary) {
    return 'Needs attention - $summary';
  }

  @override
  String get settings => 'Settings';

  @override
  String get languageSettings => 'Language';

  @override
  String get languageSettingsDesc => 'Change the app display language';

  @override
  String get knowledgeNewDiscovery => 'Knowledge new discovery';

  @override
  String discoveredNewInsightsCount(Object count) {
    return 'Discovered $count new insight(s)';
  }

  @override
  String updatedExistingInsightsCount(Object count) {
    return 'Updated $count existing insight(s)';
  }

  @override
  String get sectionNewInsights => 'New insights';

  @override
  String get sectionUpdatedInsights => 'Updated insights';

  @override
  String get unnamedInsight => 'Unnamed insight';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get copy => 'Copy';

  @override
  String get selectedLocation => 'Selected location';

  @override
  String get confirmLocationName => 'Confirm location name';

  @override
  String get confirmLocationNameHint =>
      'You can edit the name (coordinates stay the same)';

  @override
  String get nameLabel => 'Name';

  @override
  String get inputPlaceNameHint => 'Enter place name...';

  @override
  String currentCoordinates(Object lat, Object lng) {
    return 'Coordinates: $lat, $lng';
  }

  @override
  String get confirmLocation => 'Confirm location';

  @override
  String get welcomeToMemex => 'Welcome to Segunda Mente';

  @override
  String get createUserIdToStart => 'Create your profile';

  @override
  String get userIdLabel => 'Your Name / Nickname';

  @override
  String get userIdHint => 'Enter your name or nickname';

  @override
  String get pleaseEnterUserId => 'Please enter your name';

  @override
  String get userIdMaxLength => 'Name must not exceed 50 characters';

  @override
  String get startUsing => 'Continue';

  @override
  String get userIdTip => 'This will be used to personalize your experience.';

  @override
  String get setupModelConfigComplete => 'Complete & Go';

  @override
  String get aiService => 'Segunda Mente Model Service';

  @override
  String get aiModelHubTitle => 'AI models and services';

  @override
  String get aiModelHubSubtitle =>
      'Connect your own provider, such as ChatGPT by sign-in or an API key. Advanced model routing stays available when you need it.';

  @override
  String get aiSetupCurrentStatusTitle => 'Current setup';

  @override
  String get dataRouteTitle => 'Where your data goes';

  @override
  String get dataRouteTranscription => 'Audio transcription';

  @override
  String get dataRouteChat => 'Summary and chat';

  @override
  String dataRouteAudioSentTo(String host) {
    return 'Audio is sent to $host.';
  }

  @override
  String dataRouteTextSentTo(String host) {
    return 'Text is sent to $host.';
  }

  @override
  String dataRouteModel(String provider, String model) {
    return '$provider · $model';
  }

  @override
  String get dataRouteNone => 'No model is set up, so nothing is sent.';

  @override
  String get aiSetupStatusNotConfiguredTitle => 'AI service is not configured';

  @override
  String get aiSetupStatusNotConfiguredDescription =>
      'Choose one connection method to enable AI organization for records, media, and insights.';

  @override
  String get aiSetupStatusMemexTitle => 'Using Segunda Mente official service';

  @override
  String get aiSetupStatusMemexDescription =>
      'Segunda Mente will use the official connection and API credentials managed by your Segunda Mente account.';

  @override
  String get aiSetupStatusCustomTitle => 'Using custom provider settings';

  @override
  String get aiSetupStatusCustomDescription =>
      'Segunda Mente will use your configured provider credentials and model role selections.';

  @override
  String get aiSetupChooseConnectionTitle => 'Choose a connection method';

  @override
  String get aiSetupChooseConnectionDescription =>
      'Start with the path that matches how you want Segunda Mente to access AI models.';

  @override
  String get aiSetupOfficialRouteDescription =>
      'Sign in to Segunda Mente to use the official AI service.';

  @override
  String get aiSetupCustomRouteDescription =>
      'Add your own provider and API key.';

  @override
  String get modelRolesTitle => 'Choose primary model';

  @override
  String get textModelRoleTitle => 'Primary model';

  @override
  String get aiSetupAdvancedCustomizationDescription =>
      'For power users who want individual agents to use different providers or model configs.';

  @override
  String get locationProviderSettings => 'Location provider';

  @override
  String get speechProviderSettings => 'Speech transcription';

  @override
  String get advancedAgentModelAssignments => 'Agent model assignments';

  @override
  String get openAdvancedAgentModelAssignments => 'Override individual agents';

  @override
  String get aiServiceMemexRouteTitle => 'Connect through Segunda Mente';

  @override
  String get aiServiceCustomApiRouteTitle => 'I have an API key';

  @override
  String get enableAiService => 'Connect with Segunda Mente';

  @override
  String get aiServiceReadyToast => 'AI organization is on';

  @override
  String get aiServiceSettingsDescription =>
      'If you do not have an API key, use a Segunda Mente account to connect to mainstream model services.';

  @override
  String get skipForNow => 'Skip for now';

  @override
  String get clearAuth => 'Clear auth';

  @override
  String get authorizing => 'Authorizing...';

  @override
  String authFailed(Object error) {
    return 'Auth failed: $error';
  }

  @override
  String get authorized => 'Authorized';

  @override
  String authorizedAs(Object email) {
    return 'Authorized as $email';
  }

  @override
  String get authorizedSuccessfully => 'Authorized successfully';

  @override
  String get reAuthorize => 'Re-authorize';

  @override
  String get authorizeWithOpenAi => 'Authorize with OpenAI';

  @override
  String get authorizeWithGoogle => 'Authorize with Google';

  @override
  String get config => 'Config';

  @override
  String get calendar => 'Calendar';

  @override
  String get reminders => 'Reminders';

  @override
  String get writeToSystemFailed => 'Failed to write to system';

  @override
  String permissionRequired(Object name) {
    return '$name permission required';
  }

  @override
  String permissionRationale(Object name) {
    return 'Please allow the app to access your $name in Settings so we can create it for you.';
  }

  @override
  String get goToSettings => 'Go to Settings';

  @override
  String get unknownAction => 'Unknown action';

  @override
  String get discoveredCalendarEvent => 'Calendar event awaiting confirmation';

  @override
  String get discoveredReminder => 'Reminder awaiting confirmation';

  @override
  String get addToCalendar => 'Add to calendar';

  @override
  String get addToReminders => 'Add to reminders';

  @override
  String get systemActionPendingExplanation =>
      'Not added yet. Tap below to request permission and add it to your device.';

  @override
  String addedToSuccess(Object target) {
    return 'Successfully added to $target';
  }

  @override
  String get ignore => 'Ignore';

  @override
  String get confirmDelete => 'Confirm delete';

  @override
  String get confirmDeleteSessionMessage =>
      'Delete this conversation? This cannot be undone.';

  @override
  String get delete => 'Delete';

  @override
  String get deleteSuccess => 'Deleted successfully';

  @override
  String deleteFailed(Object error) {
    return 'Delete failed: $error';
  }

  @override
  String daysAgo(Object count) {
    return '$count days ago';
  }

  @override
  String get chatHistory => 'Chat history';

  @override
  String get enterFullScreenTooltip => 'Enter full screen';

  @override
  String get exitFullScreenTooltip => 'Exit full screen';

  @override
  String get noConversations => 'No conversations';

  @override
  String loadSessionListFailed(Object error) {
    return 'Failed to load session list: $error';
  }

  @override
  String yesterdayAt(Object time) {
    return 'Yesterday $time';
  }

  @override
  String get newChat => 'New chat';

  @override
  String messageCount(Object count) {
    return '$count messages';
  }

  @override
  String get organize => 'Organize';

  @override
  String get pkmCategoryProject => 'Project';

  @override
  String get pkmCategoryProjectSubtitle => 'What has a goal and an end date.';

  @override
  String get pkmCategoryArea => 'Area';

  @override
  String get pkmCategoryAreaSubtitle => 'What you look after all the time.';

  @override
  String get pkmCategoryResource => 'Resource';

  @override
  String get pkmCategoryResourceSubtitle =>
      'Subjects you like or may use later.';

  @override
  String get pkmCategoryArchive => 'Archive';

  @override
  String get pkmCategoryArchiveSubtitle => 'What is finished or on pause.';

  @override
  String get recentChanges => 'Recent changes';

  @override
  String get noRecentChangesInThreeDays => 'Nothing kept here yet';

  @override
  String get unpinned => 'Unpinned';

  @override
  String get pinnedStyle => 'Style pinned';

  @override
  String get pinnedDocuments => 'Pinned';

  @override
  String get pinDocument => 'Pin document';

  @override
  String get unpinDocument => 'Unpin document';

  @override
  String operationFailed(Object error) {
    return 'Operation failed: $error';
  }

  @override
  String get sortUpdated => 'Sort order updated';

  @override
  String sortSaveFailed(Object error) {
    return 'Failed to save sort: $error';
  }

  @override
  String get insightCardDeleted => 'Insight card deleted';

  @override
  String deleteFailedShort(Object error) {
    return 'Delete failed: $error';
  }

  @override
  String get knowledgeInsight => 'Knowledge insight';

  @override
  String get completeSort => 'Complete sort';

  @override
  String get insightUnavailableMessage =>
      'This insight is still being generated or was updated. Refresh insights and try again later.';

  @override
  String get artifactOpen => 'Open';

  @override
  String get updating => 'Updating...';

  @override
  String get update => 'Update';

  @override
  String get enabled => 'Enabled';

  @override
  String get disabled => 'Disabled';

  @override
  String confirmDeleteCharacter(Object name) {
    return 'Delete character \"$name\"? This cannot be undone.';
  }

  @override
  String get configureAiCharacter => 'Configure AI character';

  @override
  String get addCharacter => 'Add character';

  @override
  String get addCharacterSubtitle =>
      'Choose AI characters to join your insight team. They will analyze your life data from different angles.';

  @override
  String get noCharacters => 'No characters';

  @override
  String loadCharacterFailed(Object error) {
    return 'Failed to load characters: $error';
  }

  @override
  String get noTags => 'No tags';

  @override
  String get createSuccess => 'Created successfully';

  @override
  String get updateSuccess => 'Updated successfully';

  @override
  String saveFailed(Object error) {
    return 'Save failed: $error';
  }

  @override
  String get newCharacter => 'New character';

  @override
  String get editCharacter => 'Edit character';

  @override
  String get save => 'Save';

  @override
  String get characterName => 'Character name';

  @override
  String get characterNameHint => 'Give your character a name';

  @override
  String get pleaseEnterCharacterName => 'Please enter character name';

  @override
  String get tagsLabel => 'Tags';

  @override
  String get tagsHint =>
      'e.g. wisdom, recognition, macro\nSeparate multiple tags with commas';

  @override
  String get characterPersonaLabel => 'Character persona';

  @override
  String get characterPersonaHint =>
      'Include persona, style guide, example dialogue, knowledge filters, etc.\nUse ## for section headers.';

  @override
  String get characterInterestFilterLabel =>
      'Interests for automatic selection';

  @override
  String get characterInterestFilterHint =>
      'Topics that help the app choose this character to comment on an entry. Separate with commas.';

  @override
  String get pleaseEnterCharacterPersona => 'Please enter character persona';

  @override
  String permissionRequestError(Object error) {
    return 'Permission request error: $error';
  }

  @override
  String get permissionRequiredTitle => 'Permission required';

  @override
  String get permissionPermanentlyDeniedMessage =>
      'You have permanently denied this permission or the system requires it. Please enable it in system settings.';

  @override
  String get getting => 'Getting...';

  @override
  String get unauthorized => 'Unauthorized';

  @override
  String get authorizedGoToSettings =>
      'Authorized. Go to system settings to change.';

  @override
  String get location => 'Location';

  @override
  String get locationPermissionReason =>
      'For recording places and location-related features';

  @override
  String get photos => 'Photos';

  @override
  String get photosPermissionReason =>
      'For selecting photos, saving generated images, etc.';

  @override
  String get camera => 'Camera';

  @override
  String get cameraPermissionReason => 'For taking photos and videos';

  @override
  String get microphone => 'Microphone';

  @override
  String get microphonePermissionReason =>
      'For voice recognition, recording, etc.';

  @override
  String get calendarPermissionReason =>
      'For recording schedule and reading calendar events';

  @override
  String get remindersPermissionReason =>
      'For recording and reading your reminders';

  @override
  String get fitnessAndMotion => 'Fitness & motion';

  @override
  String get fitnessPermissionReason => 'For recording health and motion data';

  @override
  String get notification => 'Notification';

  @override
  String get notificationPermissionReason =>
      'For sending schedule and important reminders';

  @override
  String get memexAgentNotificationPermissionTitle =>
      'Keep Segunda Mente Agent running in the background';

  @override
  String get memexAgentNotificationPermissionMessage =>
      'Segunda Mente Agent runs locally on your device. Notifications let Segunda Mente show progress and keep processing after you leave the app or turn off the screen. If notifications are off, keep Segunda Mente open in the foreground until the task finishes.';

  @override
  String get loadDetailFailedRetryShort =>
      'Load detail failed, please retry later.';

  @override
  String get total => 'Total';

  @override
  String get estimatedCost => 'Estimated cost';

  @override
  String get byAgent => 'By Agent';

  @override
  String get timeUpdated => 'Time updated';

  @override
  String updateFailed(Object error) {
    return 'Update failed: $error';
  }

  @override
  String get locationUpdated => 'Location updated';

  @override
  String get confirmDeleteCardMessage =>
      'Delete this card? This cannot be undone.';

  @override
  String get cardDetailNotFound => 'Card detail not found';

  @override
  String get saySomething => 'Say something...';

  @override
  String get relatedMemories => 'Related memories';

  @override
  String get viewMore => 'View more';

  @override
  String get relatedRecords => 'Related records';

  @override
  String get reply => 'Reply';

  @override
  String commentReplyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String get commentCancelReply => 'Cancel reply';

  @override
  String get replySent => 'Reply sent';

  @override
  String get insightTemplateGalleryTitle => 'Insight card templates';

  @override
  String get timelineTemplateGalleryTitle => 'Timeline card templates';

  @override
  String get timelineFilterAll => 'ALL';

  @override
  String get timelineFilterFavorites => 'Favorites';

  @override
  String get addToFavorites => 'Add to favorites';

  @override
  String get removeFromFavorites => 'Remove from favorites';

  @override
  String get favoriteEntry => 'Favorite';

  @override
  String get favoritesEmptyTitle => 'No favorite entries yet';

  @override
  String get favoritesEmptyHint =>
      'Bookmark entries from their detail view to find them here.';

  @override
  String get insights => 'Insights';

  @override
  String get memoryTitle => 'Memory';

  @override
  String get longTermProfile => 'Long-term Profile';

  @override
  String get recentBuffer => 'Recent Buffer';

  @override
  String get agentConfiguration => 'Agent Configuration';

  @override
  String get resetToDefaults => 'Reset to Defaults';

  @override
  String get resetAllAgentConfigurationsTitle =>
      'Reset All Agent Configurations';

  @override
  String get resetAllAgentConfigurationsMessage =>
      'Are you sure you want to reset all agent configurations to their default values? This action cannot be undone.';

  @override
  String get resetButton => 'Reset';

  @override
  String loadDataFailed(Object error) {
    return 'Failed to load data: $error';
  }

  @override
  String saveConfigFailed(Object error) {
    return 'Failed to save config: $error';
  }

  @override
  String get selectLlmClient => 'Select LLM Client:';

  @override
  String get agentConfigurationsReset => 'Agent configurations reset';

  @override
  String resetFailed(Object error) {
    return 'Failed to reset: $error';
  }

  @override
  String get modelConfiguration => 'Model Configuration';

  @override
  String get resetAllConfigurationsTitle => 'Reset All Configurations';

  @override
  String get resetAllModelConfigurationsMessage =>
      'Are you sure you want to reset all model configurations to their default values? This action cannot be undone.';

  @override
  String get modelConfigurationsReset => 'Model configurations reset';

  @override
  String get cannotDeleteDefaultConfiguration =>
      'Cannot delete default configuration';

  @override
  String get cannotDeleteConfigurationTitle => 'Cannot Delete Configuration';

  @override
  String configUsedByAgentsMessage(Object agentList) {
    return 'This configuration is currently used by the following agents:\n\n$agentList\n\nPlease reassign these agents before deleting.';
  }

  @override
  String get ok => 'OK';

  @override
  String get deleteConfigurationTitle => 'Delete Configuration';

  @override
  String confirmDeleteConfigMessage(Object key) {
    return 'Are you sure you want to delete \"$key\"?';
  }

  @override
  String get defaultLabel => 'Default';

  @override
  String get setAsDefault => 'Set as default';

  @override
  String get invalidJsonInExtraField => 'Invalid JSON in Extra field';

  @override
  String get keyAlreadyExists => 'Key already exists';

  @override
  String get resetConfigurationTitle => 'Reset Configuration';

  @override
  String get resetConfigurationMessage =>
      'Reset this configuration to its initial default values? Current changes will be lost.';

  @override
  String get configurationResetPressSave =>
      'Configuration reset. Press Save to apply.';

  @override
  String get addConfiguration => 'Add Configuration';

  @override
  String get editConfiguration => 'Edit Configuration';

  @override
  String get duplicateConfiguration => 'Duplicate Configuration';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get keyIdLabel => 'Config ID';

  @override
  String get keyIdHelper => 'Name this setup, such as gemini or work-gpt.';

  @override
  String get required => 'Required';

  @override
  String get clientLabel => 'Model provider';

  @override
  String get providerGroupOpenAi => 'OpenAI';

  @override
  String get providerGroupAnthropic => 'Anthropic';

  @override
  String get providerGroupGoogle => 'Google';

  @override
  String get providerGroupOthers => 'Popular';

  @override
  String get providerOpenAiApiKey => 'API Key';

  @override
  String get providerOpenAiResponses => 'API Key (Responses)';

  @override
  String get providerChatGptOauth => 'ChatGPT Pro/Plus';

  @override
  String get providerClaudeApiKey => 'API Key';

  @override
  String get providerBedrockSecret => 'Bedrock Secret';

  @override
  String get providerGemini => 'Gemini';

  @override
  String get providerGeminiOauth => 'Gemini (Google OAuth)';

  @override
  String get providerOpenRouter => 'OpenRouter';

  @override
  String get providerOllama => 'Ollama (Local)';

  @override
  String get providerMemex => 'Segunda Mente proxy service';

  @override
  String get memexSignIn => 'Sign In';

  @override
  String get memexCreateAccount => 'Create Account';

  @override
  String get memexUsername => 'Username';

  @override
  String get memexPassword => 'Password';

  @override
  String get memexCreateAccountLink => 'Create account';

  @override
  String get memexSignInLink => 'Sign in instead';

  @override
  String get memexTopUp => 'Top up to start using Segunda Mente';

  @override
  String get memexTopUpSuccess => 'Top up successful!';

  @override
  String get memexFillAllFields => 'Please fill in all fields';

  @override
  String get memexUsernameTooShort => 'Username must be at least 6 characters';

  @override
  String get memexAuthFailed => 'Authentication failed';

  @override
  String get memexPaymentFailed => 'Failed to create payment';

  @override
  String get memexLogout => 'Logout';

  @override
  String get memexTopUpButton => 'Top up';

  @override
  String get memexTopUpChooseAmount => 'Choose an amount';

  @override
  String memexTopUpEstimatedRecords(Object range) {
    return 'About $range records';
  }

  @override
  String get memexTopUpPlanStarter => 'Starter';

  @override
  String get memexTopUpPlanEveryday => 'Everyday';

  @override
  String get memexTopUpPlanHighVolume => 'High volume';

  @override
  String get memexTopUpPlanCustom => 'Custom credits';

  @override
  String get memexTopUpPlanStarterSubtitle => 'Good for trying Segunda Mente';

  @override
  String get memexTopUpPlanEverydaySubtitle => 'Good for regular organizing';

  @override
  String get memexTopUpPlanHighVolumeSubtitle => 'Good for larger batches';

  @override
  String get memexTopUpPlanCustomSubtitle => 'Enter USD 1-10,000';

  @override
  String get memexTopUpCustomEstimate =>
      'Estimate is based on the amount entered';

  @override
  String get memexCustomAmount => 'Custom Amount';

  @override
  String get memexViewHistory => 'Usage History';

  @override
  String memexBalanceLabel(Object amount) {
    return 'Balance: $amount';
  }

  @override
  String get memexConfirmPassword => 'Confirm Password';

  @override
  String get memexPasswordMismatch => 'Passwords do not match';

  @override
  String memexPayAmount(Object amount) {
    return 'Top up $amount';
  }

  @override
  String get modelIdLabel => 'Model';

  @override
  String get modelIdHelper => 'e.g. gemini-3.1-pro-preview, gpt-4o';

  @override
  String get fetchingModels => 'Fetching models...';

  @override
  String get fetchModelsButton => 'Fetch Models';

  @override
  String get enterApiKeyFirst => 'Enter API Key first to fetch models';

  @override
  String get apiKeyLabel => 'API Key';

  @override
  String get baseUrlLabel => 'API endpoint';

  @override
  String get advancedSettings => 'Advanced Settings';

  @override
  String get testConnectionSuccess => 'Connection Successful';

  @override
  String get testConnectionFailed => 'Connection Failed';

  @override
  String get testTypeText => 'Text';

  @override
  String get testTypeStreaming => 'Stream';

  @override
  String get testTypeJson => 'JSON';

  @override
  String get testTypeVision => 'Vision';

  @override
  String get testTypeAudio => 'Audio';

  @override
  String get catalogStatusSupported => 'Supported';

  @override
  String get catalogStatusAccessible => 'On this account';

  @override
  String get catalogStatusUntested => 'Not tested';

  @override
  String get capabilityYes => 'Yes';

  @override
  String get capabilityNo => 'No';

  @override
  String get capabilityNotTested => 'Not tested';

  @override
  String capabilityMissingWarning(String capabilities) {
    return 'Missing capability: $capabilities';
  }

  @override
  String get testButton => 'Test';

  @override
  String get testing => 'Testing...';

  @override
  String get proxyUrlOptional => 'Proxy URL (Optional)';

  @override
  String get proxyUrlHelper => 'e.g. http://127.0.0.1:7890';

  @override
  String get temperatureLabel => 'Temperature';

  @override
  String get topPLabel => 'Top P';

  @override
  String get maxTokensLabel => 'Max Tokens';

  @override
  String get extraParamsJson => 'Extra Params (JSON)';

  @override
  String get invalidJson => 'Invalid JSON';

  @override
  String get warning => 'Incomplete Setup';

  @override
  String get invalidConfigurationWarning =>
      'The configuration is not complete yet (e.g., API Key or Model ID is missing). You can still save and configure it later. Continue?';

  @override
  String invalidModelConfigDetailed(Object agentId, Object configKey) {
    return 'Configure an AI model in Settings to use $agentId ($configKey).';
  }

  @override
  String get discardChangesTitle => 'Leave this page?';

  @override
  String get discardChangesMessage =>
      'If you made any changes, please save them before leaving.';

  @override
  String get discardButton => 'Discard';

  @override
  String get chooseLanguage => 'Choose Language';

  @override
  String get chooseAvatar => 'Choose Avatar';

  @override
  String get configureNow => 'Configure Now';

  @override
  String get modelNotConfiguredBanner =>
      'AI model not configured yet. Set it up to unlock all features.';

  @override
  String get processingStatus => 'Processing';

  @override
  String get waitingForConnectionStatus => 'Waiting for connection';

  @override
  String get failedStatus => 'Failed';

  @override
  String get failureReason => 'Failure Reason';

  @override
  String get unknownError => 'Unknown error occurred';

  @override
  String get enableFitness => 'Enable Fitness';

  @override
  String get fitnessBannerMessage =>
      'Allow fitness access to track your health and activity data.';

  @override
  String get fitnessDismissTitle => 'Skip Fitness Access?';

  @override
  String get fitnessDismissMessage =>
      'Without fitness permission, the app won\'t be able to automatically collect your health data for insights and auto-recording.';

  @override
  String get skipAnyway => 'Skip Anyway';

  @override
  String get proModelHint =>
      'This model requires a ChatGPT Pro/Plus subscription.';

  @override
  String get searchKnowledgeBase => 'Search knowledge base...';

  @override
  String get searchKnowledgeHint =>
      'Enter keyword to search file names or content';

  @override
  String noSearchResults(Object query) {
    return 'No results found for \"$query\"';
  }

  @override
  String get onlyMarkdownPreview => 'Only Markdown preview supported';

  @override
  String get backupAndRestore => 'Backup & Restore';

  @override
  String get manualBackupAndRestore => 'Manual Backup & Restore';

  @override
  String get backupOperationInProgressNotice =>
      'Please wait until the current backup or restore operation finishes.';

  @override
  String get createBackup => 'Create Backup';

  @override
  String get restoreBackup => 'Restore Backup';

  @override
  String get backupDescription =>
      'Pack all your data (cards, knowledge base, insights, settings) into a .memex file. Save it to iCloud Drive, Google Drive, or any location via the share sheet.';

  @override
  String get selectBackupFile => 'Select Backup File';

  @override
  String get estimatedSize => 'Estimated size';

  @override
  String get backupComplete => 'Backup created';

  @override
  String backupFailed(Object error) {
    return 'Backup failed: $error';
  }

  @override
  String get confirmRestore => 'Confirm Restore';

  @override
  String get confirmRestoreMessage =>
      'Restoring will overwrite all current data including cards, knowledge base, insights, and settings. This cannot be undone. Continue?';

  @override
  String get confirmRestoreFreshInstallMessage =>
      'This will restore your journal, settings, and history from this backup and finish setup.';

  @override
  String get orDivider => 'or';

  @override
  String get restoreBackupOnboardingHint =>
      'Recover your journal from a .memex file';

  @override
  String get restoreComplete => 'Restore complete';

  @override
  String get restoreRestartHint =>
      'Data has been restored. The app will reload to apply all changes.';

  @override
  String restoreFailed(Object error) {
    return 'Restore failed: $error';
  }

  @override
  String get invalidBackupFile =>
      'Invalid backup file. Please select a .memex file.';

  @override
  String get automaticBackup => 'Automatic Backup';

  @override
  String get backupLocation => 'Location';

  @override
  String get backupLocationDetails => 'Location details';

  @override
  String get backupLocationSummary => 'Shown in app';

  @override
  String get backupLocationFullPath => 'Full path';

  @override
  String get backupLocationUri => 'Folder access URI';

  @override
  String get copyBackupLocationPath => 'Copy path';

  @override
  String get backupLocationCopied => 'Backup location copied';

  @override
  String androidBackupLocationSelected(Object folderName) {
    return 'Selected folder: $folderName';
  }

  @override
  String get iosICloudBackupLocation => 'iCloud Drive > Memex > Backups';

  @override
  String get iosAppDocumentsBackupLocation =>
      'Files > On My iPhone > Memex > Backups';

  @override
  String get autoBackupStatus => 'Status';

  @override
  String get noAutoBackupYet => 'No automatic backup yet';

  @override
  String lastBackupAt(Object time) {
    return 'Last backup: $time';
  }

  @override
  String get autoBackupRetention => 'Retention';

  @override
  String autoBackupRetentionDays(Object days) {
    return '$days days';
  }

  @override
  String get autoBackupRetentionForever => 'Keep forever';

  @override
  String get autoBackupMaxSize => 'Storage cap';

  @override
  String get createSnapshotNow => 'Back up now';

  @override
  String get backupLocationMenu => 'Change location';

  @override
  String get defaultBackupLocation => 'Default backup folder';

  @override
  String get defaultBackupLocationAndroidDesc =>
      'Use Segunda Mente\'s app-specific external files folder. No storage permission needed.';

  @override
  String get chooseBackupLocation => 'Choose backup folder';

  @override
  String get chooseBackupLocationAndroidDesc =>
      'Pick a folder with Android\'s system picker and grant Segunda Mente persistent access.';

  @override
  String get storedBackups => 'Stored Backups';

  @override
  String get noStoredBackups =>
      'Automatic backups will appear here after the first snapshot.';

  @override
  String get backupTypeAutoSnapshot => 'Automatic snapshot';

  @override
  String get backupTypeSafetySnapshot => 'Safety snapshot';

  @override
  String get backupTypeManualBackup => 'Manual backup';

  @override
  String get refresh => 'Refresh';

  @override
  String get restoreThisBackup => 'Restore this backup';

  @override
  String get deleteThisBackup => 'Delete this backup';

  @override
  String get confirmDeleteBackup => 'Delete backup?';

  @override
  String confirmDeleteBackupMessage(Object fileName) {
    return 'Delete $fileName? This removes the stored backup file and cannot be undone.';
  }

  @override
  String backupDeleted(Object fileName) {
    return 'Backup deleted: $fileName';
  }

  @override
  String backupDeleteFailed(Object error) {
    return 'Could not delete backup: $error';
  }

  @override
  String get creatingSafetySnapshot => 'Creating safety snapshot...';

  @override
  String autoBackupCreated(Object fileName) {
    return 'Snapshot created: $fileName';
  }

  @override
  String backupLocationFailed(Object error) {
    return 'Could not update backup location: $error';
  }

  @override
  String get backupImportCreatedAt => 'Created';

  @override
  String get backupImportSourceVersion => 'Source version';

  @override
  String get backupImportFlavor => 'Build';

  @override
  String get backupLegacyFormat => 'Legacy backup (no manifest)';

  @override
  String get restoreInProgress => 'Restoring backup...';

  @override
  String get backupProgressPackingWorkspace => 'Packing workspace...';

  @override
  String get backupProgressPackingSettings => 'Packing settings...';

  @override
  String get backupProgressPackingDatabase => 'Packing database...';

  @override
  String get backupProgressCompressing => 'Compressing...';

  @override
  String get backupProgressInspectingBackup => 'Inspecting backup...';

  @override
  String get backupProgressPreparingRestore => 'Preparing restore...';

  @override
  String get backupProgressStoppingBackgroundWork =>
      'Stopping background work...';

  @override
  String get backupProgressRestoringSettings => 'Restoring settings...';

  @override
  String get backupProgressRestoringDatabase => 'Restoring database...';

  @override
  String get backupProgressRestoringWorkspace => 'Restoring workspace...';

  @override
  String get backupProgressRebuildingCache => 'Rebuilding cache...';

  @override
  String get exportAsMarkdown => 'Export as Markdown';

  @override
  String get exportAsMarkdownDescription =>
      'Export journal entries, knowledge notes, and referenced media as a portable .zip archive of Markdown files.';

  @override
  String get exportMarkdownComplete => 'Markdown export ready';

  @override
  String get exportMarkdownEmpty =>
      'There are no journal entries or knowledge notes to export yet.';

  @override
  String exportMarkdownFailed(Object error) {
    return 'Markdown export failed: $error';
  }

  @override
  String get exportMarkdownProgressScanningEntries =>
      'Reading journal entries...';

  @override
  String get exportMarkdownProgressScanningKnowledge =>
      'Reading knowledge notes...';

  @override
  String get exportMarkdownProgressPackingArchive =>
      'Packing Markdown archive...';

  @override
  String get exportAsPdf => 'Export as PDF';

  @override
  String get exportAsPdfDescription =>
      'Generate a readable PDF book of your journal entries for archiving, printing, or sharing.';

  @override
  String get exportPdfDialogTitle => 'Export journal as PDF';

  @override
  String get exportPdfRangeAll => 'All entries';

  @override
  String get exportPdfRangeLast30Days => 'Last 30 days';

  @override
  String get exportPdfRangeThisYear => 'This year';

  @override
  String get exportPdfRangeCustom => 'Custom date range';

  @override
  String get exportPdfStartDate => 'Start date';

  @override
  String get exportPdfEndDate => 'End date';

  @override
  String get exportPdfAction => 'Export PDF';

  @override
  String get exportPdfComplete => 'PDF export ready';

  @override
  String get exportPdfEmpty =>
      'No journal entries found for the selected period.';

  @override
  String exportPdfFailed(Object error) {
    return 'PDF export failed: $error';
  }

  @override
  String get exportPdfProgressScanningEntries => 'Reading journal entries...';

  @override
  String get exportPdfProgressCompilingPdf => 'Generating PDF book...';

  @override
  String get exportPdfProgressWritingFile => 'Saving PDF file...';

  @override
  String get dataStorage => 'Data Storage';

  @override
  String get dataStorageDescriptionAndroid =>
      'Choose a custom folder to store your workspace. Data is kept when you reinstall the app.';

  @override
  String get dataStorageDescriptionIOS =>
      'Turn on iCloud to sync your workspace across devices and keep data when you reinstall the app.';

  @override
  String get storageLocationApp => 'App storage';

  @override
  String get storageLocationAppDesc =>
      'Data is stored inside the app and will be removed when you uninstall.';

  @override
  String get storageLocationCustom => 'Device storage (custom folder)';

  @override
  String get storageLocationCustomDesc =>
      'Store data in a folder you choose. Data persists across reinstall if the folder remains.';

  @override
  String get storageLocationICloud => 'Store in iCloud';

  @override
  String get storageLocationICloudDesc =>
      'Sync your workspace across Apple devices. Data stays after reinstall.';

  @override
  String storageLocationCurrent(Object location) {
    return 'Current: $location';
  }

  @override
  String get icloudRequiresCapability =>
      'Sign in to iCloud and turn on iCloud Drive to use iCloud storage.';

  @override
  String get loadingFromICloud => 'Restoring data from iCloud…';

  @override
  String get switchingToICloud => 'Switching to iCloud storage…';

  @override
  String get switchingStorage => 'Switching storage…';

  @override
  String get storageSwitchFailed =>
      'Could not switch storage location. Your current storage was kept.';

  @override
  String get customFolderAccessDenied =>
      'Cannot read or write this folder. Please grant storage permission or choose another location.';

  @override
  String get configured => 'Configured';

  @override
  String get apiKeyNotSet => 'API Key not set — tap to configure';

  @override
  String get aiGeneratedLabel => 'AI Generated';

  @override
  String sourceTraceWithCount(Object count) {
    return 'SOURCE TRACE ($count)';
  }

  @override
  String get deleteAccount => 'Delete Account';

  @override
  String get deleteAccountDesc =>
      'Permanently delete all local data and reset the app.';

  @override
  String get deleteAccountBusySubtitle =>
      'Waiting for background tasks to finish...';

  @override
  String get deleteAccountConfirmTitle => 'Delete Account?';

  @override
  String get deleteAccountConfirmMessage =>
      'This will permanently delete all your data including timeline cards, knowledge base, recordings, and settings. This action cannot be undone.';

  @override
  String deleteAccountTypeName(Object name) {
    return 'Type \"$name\" to confirm';
  }

  @override
  String get deleteAccountTypeHint => 'Enter your username to confirm';

  @override
  String get deleteAccountInProgress =>
      'Waiting for background tasks before deleting your account...';

  @override
  String get deleteAccountNotRemovedHint =>
      'Your data has not been removed yet.';

  @override
  String get clearTokenInProgress =>
      'Waiting for background tasks before clearing the user...';

  @override
  String get clearTokenNotClearedHint =>
      'Your current session has not been signed out yet.';

  @override
  String get backgroundTasksStillRunningError =>
      'Some background tasks are still finishing. Try again in a moment.';

  @override
  String get workspaceTeardownGenericError =>
      'Could not complete the operation right now. Try again in a moment.';

  @override
  String get llmConsentTitle => 'Data Sharing Consent';

  @override
  String llmConsentMessage(Object provider) {
    return 'To enable AI features, Segunda Mente needs to send your data to $provider for processing. This includes:\n\n• Text you enter (notes, voice transcriptions)\n• Photo metadata and extracted text (OCR)\n• Health and fitness summaries\n• Timeline card content\n\nYour data is sent directly from your device to $provider. Segunda Mente does not store or relay your data through any other server.\n\nPlease review $provider\'s privacy policy for how they handle your data.\n\nDo you agree to send your data to $provider for AI processing?';
  }

  @override
  String get llmConsentAgree => 'I Agree';

  @override
  String get llmConsentDecline => 'Decline';

  @override
  String get customAgents => 'Custom Agents';

  @override
  String get noCustomAgents => 'No custom agents configured.';

  @override
  String get deleteAgent => 'Delete Agent';

  @override
  String deleteAgentConfirm(Object name) {
    return 'Delete custom agent \"$name\"?';
  }

  @override
  String get deleted => 'Deleted';

  @override
  String get saved => 'Saved';

  @override
  String get newAgent => 'New Agent';

  @override
  String get editAgent => 'Edit Agent';

  @override
  String get agentName => 'Agent Name';

  @override
  String get agentNameHint => 'my-custom-agent';

  @override
  String get agentNameRequired => 'Required';

  @override
  String get agentNameInvalid => 'Only letters, digits, and hyphens';

  @override
  String get agentNameExists => 'Name already exists';

  @override
  String get hostAgentType => 'Host Agent Type';

  @override
  String get skillDirectory => 'Skill Directory';

  @override
  String get skillDirInvalid => 'Must be a relative path (no leading / or ..)';

  @override
  String get workingDirectory => 'Working Directory (optional)';

  @override
  String get workingDirectoryHint => 'Leave empty for workspace default';

  @override
  String get llmConfig => 'LLM Config';

  @override
  String get eventType => 'Event Type';

  @override
  String get executionMode => 'Execution Mode';

  @override
  String get executionModeAsync => 'Async';

  @override
  String get executionModeSync => 'Sync';

  @override
  String get dependsOn => 'Depends On';

  @override
  String get dependsOnHint => 'Select dependencies';

  @override
  String get priority => 'Priority';

  @override
  String get maxRetries => 'Max Retries';

  @override
  String get systemPromptLabel => 'System Prompt (optional)';

  @override
  String get systemPromptHint =>
      'Additional instructions appended to host agent prompt';

  @override
  String get eventSerializer => 'Event Serializer';

  @override
  String get eventSerializerDefault => 'Default (XML)';

  @override
  String get enabledLabel => 'Enabled';

  @override
  String get skillsManagement => 'Skills Management';

  @override
  String get skillsManagementEmpty => 'No skills yet';

  @override
  String get skillsUnsavedLabel => 'Unsaved';

  @override
  String get skillsUserNotFound =>
      'No active user session found. Sign in and try again.';

  @override
  String get skillsDirectoryLoadFailed => 'Could not load this skills folder.';

  @override
  String get skillsFileLoadFailed => 'Could not read this skill file.';

  @override
  String get downloadSkill => 'Download Skill';

  @override
  String get downloading => 'Downloading...';

  @override
  String get downloadSuccess => 'Skill downloaded successfully';

  @override
  String downloadFailed(Object error) {
    return 'Download failed: $error';
  }

  @override
  String get deleteConfirm => 'Confirm Delete';

  @override
  String deleteConfirmMessage(String name) {
    return 'Are you sure you want to delete \"$name\"?';
  }

  @override
  String get invalidUrl => 'Please enter a valid URL';

  @override
  String get urlHint => 'https://example.com/skill.zip';

  @override
  String get newFolder => 'New Folder';

  @override
  String get newFile => 'New File';

  @override
  String get folderName => 'Folder Name';

  @override
  String get fileName => 'File Name';

  @override
  String get nameRequired => 'Name is required';

  @override
  String get nameInvalid => 'Name cannot contain / or ..';

  @override
  String createFailed(Object error) {
    return 'Create failed: $error';
  }

  @override
  String get fileContent => 'File Content';

  @override
  String get saveSuccess => 'Saved successfully';

  @override
  String downloadToCurrentDir(String dir) {
    return 'The zip will be extracted to current directory: $dir';
  }

  @override
  String get privacyPolicy => 'Privacy Policy';

  @override
  String get privacyPolicyDesc => 'How Segunda Mente handles your data';

  @override
  String get llmAuthError =>
      'API authentication failed. Please check your LLM configuration in Settings.';

  @override
  String get llmBadRequestError =>
      'The request was rejected by the LLM provider. The input format may not be supported by the current model.';

  @override
  String get llmRateLimitError =>
      'API rate limit exceeded. Please try again later.';

  @override
  String get llmServerError =>
      'LLM service is temporarily unavailable. Please try again later.';

  @override
  String get llmNetworkError =>
      'Network connection failed. Please check your internet connection.';

  @override
  String get llmUnknownError =>
      'An unexpected error occurred while processing your content.';

  @override
  String get llmErrorDialogTitle => 'Processing Failed';

  @override
  String get goToModelConfig => 'Go to Settings';

  @override
  String get speechModelDownloadTitle => 'Download Speech Model';

  @override
  String speechModelDownloadDesc(Object sizeMB) {
    return 'A one-time model download (~${sizeMB}MB) is required.\n\nOnce downloaded, transcription runs entirely on-device.';
  }

  @override
  String get speechModelStartDownload => 'Start Download';

  @override
  String get speechModelDownloading => 'Downloading model...';

  @override
  String get speechModelConnecting => 'Connecting...';

  @override
  String get speechModelExtracting => 'Extracting model...';

  @override
  String speechModelDownloadProgressMb(Object downloadedMB, Object totalMB) {
    return '$downloadedMB / $totalMB MB';
  }

  @override
  String get speechModelDownloadErrorTitle => 'Download failed';

  @override
  String get speechModelDownloadNetworkError =>
      'Could not download the speech model. Check your internet connection and try again, or switch to cloud transcription in Settings.';

  @override
  String get speechModelDownloadCorruptError =>
      'The downloaded speech model file was incomplete or corrupted. Try downloading again, or switch to cloud transcription in Settings.';

  @override
  String get speechModelDownloadGenericError =>
      'Could not prepare the speech model right now. Try again or switch to cloud transcription in Settings.';

  @override
  String get voiceRecordingStartFailed =>
      'Could not start voice recording. Please try again.';

  @override
  String get speechModelMissingHint =>
      'The on-device speech model is not downloaded. Download it in Settings > On-device transcription, or turn that option off to transcribe with ChatGPT.';

  @override
  String get speechModelReady => 'Speech model downloaded and ready.';

  @override
  String get speechModelMissing =>
      'Speech model not downloaded. Without it, the microphone cannot transcribe.';

  @override
  String speechModelDownloadButton(Object sizeMB) {
    return 'Download model (~$sizeMB MB)';
  }

  @override
  String get deleteSpeechModel => 'Delete speech model';

  @override
  String get confirmDeleteSpeechModelMessage =>
      'Delete the downloaded local speech recognition model files? They will be downloaded again the next time local speech-to-text is used.';

  @override
  String get speechModelDeletedSuccess => 'Speech model files deleted';

  @override
  String get speechModelNotDownloaded =>
      'No downloaded speech model files found';

  @override
  String speechModelDeleteFailed(Object error) {
    return 'Failed to delete speech model files: $error';
  }

  @override
  String get speechModelDeleteError =>
      'Could not delete the speech model. Please try again.';

  @override
  String get speechTranscribing => 'Recognizing...';

  @override
  String get speechNoResult => 'No speech detected';

  @override
  String get useLocalSpeechToTextTitle => 'On-device transcription';

  @override
  String get chatBubbleTitle => 'Chat bubble';

  @override
  String get chatBubbleDescription =>
      'Keep a floating shortcut to chat over other apps.';

  @override
  String get chatBubblePosted =>
      'If the bubble is still hidden, tap the bubble icon on the notification or allow bubbles in Android settings.';

  @override
  String get chatBubbleNotifications =>
      'Allow notifications to turn on the bubble.';

  @override
  String get chatBubbleOpenSettings => 'Android settings';

  @override
  String get chatBubbleError => 'Could not change the chat bubble. Try again.';

  @override
  String get useLocalSpeechToTextDesc =>
      'On: Whisper turbo transcribes Portuguese on your device without sending audio. Download the model below. Off: audio goes straight to ChatGPT (or your configured cloud model).';

  @override
  String get pendingAiProcessingHint => 'Set up AI model to process';

  @override
  String get demoWelcome =>
      'Welcome to Segunda Mente!\nSee three ways to record, organize, and find your moments again.';

  @override
  String get demoTapAdd => 'Tap here to create your first record';

  @override
  String get demoTapSend => 'Tap to send your first record';

  @override
  String get demoTapCard => 'Tap to see how AI organized your record';

  @override
  String get demoDetailHint =>
      'This is your AI-organized record detail. Scroll around, then go back to continue the tour.';

  @override
  String get demoTapInsight => 'Tap to see AI-generated insights';

  @override
  String get demoTapKnowledge => 'Check your auto-organized knowledge files';

  @override
  String get demoDone => 'Start recording your life.';

  @override
  String get demoStartTour => 'Start tour';

  @override
  String get demoGetStarted => 'Get Started';

  @override
  String get demoSkip => 'Skip';

  @override
  String get demoPrefillText =>
      'Hello Segunda Mente! This is my first record 🎉';

  @override
  String get visionBadge => 'Vision';

  @override
  String get notMultimodalHint =>
      'Segunda Mente relies on multimodal model capabilities for media analysis. If your records contain images, please make sure the model you configured supports image input.';

  @override
  String get defaultModelPrefix => 'Default';

  @override
  String get recommendedBadge => 'Recommended';

  @override
  String get readOnlyBadge => 'CHAT';

  @override
  String get switchCompanion => 'Switch companion';

  @override
  String get personaChatInputHint => 'Type a message...';

  @override
  String get personaChatWelcomeTitle => 'Ready to talk?';

  @override
  String get personaChatWelcomeHint => 'Write a message to get started.';

  @override
  String get personaChatThinking => 'Thinking...';

  @override
  String get today => 'Today';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get showInsightTextTitle => 'Show Segunda Mente insight comment';

  @override
  String get showInsightTextDesc =>
      'Whether to show the Segunda Mente insight as a pinned comment in the card detail comment section.';

  @override
  String get enableCharacterCommentTitle => 'Character auto-comment';

  @override
  String get enableCharacterCommentDesc =>
      'Characters automatically comment on new records.';

  @override
  String get maxCommentCharactersTitle => 'Max commenting characters';

  @override
  String get maxCommentCharactersDesc =>
      'How many characters can participate in the live group discussion on each record. Defaults to up to 15 relevant voices.';

  @override
  String replyTo(String name) {
    return 'Reply to $name';
  }

  @override
  String get cdnSignalsComments => 'New reply received';

  @override
  String get cdnSignalsInsight => 'New insight generated';

  @override
  String get cdnSignalsBoth => 'New reply and insight';

  @override
  String get untitledCard => 'Untitled card';

  @override
  String get locationContextTitle => 'Location Context';

  @override
  String get locationContextDescription =>
      'Current city and neighborhood context for agent chat';

  @override
  String get locationContextAttachTitle => 'Attach current location to chat';

  @override
  String get locationContextAttachDesc =>
      'Uses device GPS and reverse geocoding to provide city, district, and neighborhood context to the agent.';

  @override
  String get reverseGeocodingProvider => 'Reverse geocoding provider';

  @override
  String get contextGranularity => 'Context granularity';

  @override
  String get granularityCity => 'City';

  @override
  String get granularityDistrict => 'District';

  @override
  String get granularityNeighborhood => 'Neighborhood';

  @override
  String get granularityStreet => 'Street';

  @override
  String get granularityFullAddress => 'Full address candidate';

  @override
  String get locationFreshness => 'Location freshness';

  @override
  String minutesShort(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get oneHour => '1 hour';

  @override
  String get testCurrentLocation => 'Test current location';

  @override
  String locationTestFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get locationDebugGps => 'GPS';

  @override
  String get locationDebugReverseGeocode => 'Reverse geocode';

  @override
  String get locationDebugProvider => 'Provider';

  @override
  String get locationDebugAgentContext => 'Agent context';

  @override
  String get locationDebugSource => 'Source';

  @override
  String get locationDebugAddressSummary => 'Address summary';

  @override
  String get locationDebugFullAddress => 'Full address';

  @override
  String get locationDebugCoordinates => 'Coordinates';

  @override
  String get locationDebugAccuracy => 'Accuracy';

  @override
  String get locationDebugReason => 'Reason';

  @override
  String get locationDebugOk => 'OK';

  @override
  String get locationDebugUnavailable => 'unavailable';

  @override
  String get locationDebugInjected => 'injected';

  @override
  String get locationDebugNotInjected => 'not injected';

  @override
  String get locationStatusUpdatedAt => 'Updated';

  @override
  String get locationStatusSuccessTitle => 'Current location is ready';

  @override
  String get locationStatusSuccessBody =>
      'Segunda Mente can attach this location summary when location context is relevant.';

  @override
  String get locationStatusApproximateTitle => 'Approximate location only';

  @override
  String get locationStatusApproximateBody =>
      'Accuracy looks city or area level. You can keep using it, or enable Precise Location in system settings for a tighter context.';

  @override
  String get locationStatusServiceDisabledTitle => 'System location is off';

  @override
  String get locationStatusServiceDisabledBody =>
      'Segunda Mente only uses device GPS and will not infer location from network or IP. On Android, open Location settings; on iOS, enable Settings > Privacy & Security > Location Services.';

  @override
  String get locationStatusPermissionDeniedTitle =>
      'Location permission is needed';

  @override
  String get locationStatusPermissionDeniedBody =>
      'Allow Segunda Mente to use location while testing or when location context is needed. Always access is not requested.';

  @override
  String get locationStatusPermissionForeverTitle =>
      'Location permission is blocked';

  @override
  String get locationStatusPermissionForeverBody =>
      'Open app settings and allow location for Segunda Mente. On iOS, While Using the App is enough.';

  @override
  String get locationStatusDisabledTitle => 'Location Context is off';

  @override
  String get locationStatusDisabledBody =>
      'Turn on the switch above and save when you want Segunda Mente to attach device location to agent context.';

  @override
  String get locationStatusGeocodeUnavailableTitle =>
      'GPS works, address lookup failed';

  @override
  String get locationStatusGeocodeUnavailableBody =>
      'Segunda Mente has coordinates but will not inject GPS-only context into the agent. Check the reverse geocoding provider and try again.';

  @override
  String get locationStatusUnavailableTitle => 'Location unavailable';

  @override
  String get locationStatusUnavailableBody =>
      'Check system location services and app permission, then test again.';

  @override
  String get allowLocationPermissionButton => 'Allow location permission';

  @override
  String get openAppSettingsButton => 'Open app settings';

  @override
  String get openLocationSettingsButton => 'Open location settings';

  @override
  String get locationSettingsOpenFailed => 'Could not open system settings.';

  @override
  String locationActionFailed(String error) {
    return 'Location action failed: $error';
  }

  @override
  String get settingsSearchPlaceholder => 'Search settings...';

  @override
  String get settingsSearchEmpty => 'No matching settings found';

  @override
  String get importCharacterCard => 'Import Character Card';

  @override
  String get firstMessageLabel => 'First Message';

  @override
  String get firstMessageHint =>
      'Greeting sent on first conversation (optional)';

  @override
  String get systemPromptOverrideLabel => 'System Prompt Override';

  @override
  String get systemPromptOverrideHint =>
      'Override default system prompt (advanced, optional)';

  @override
  String get postHistoryInstructionsLabel => 'Post-History Instructions';

  @override
  String get postHistoryInstructionsHint =>
      'Instructions injected after chat history, before reply (optional)';

  @override
  String get mesExampleLabel => 'Message Examples';

  @override
  String get mesExampleHint =>
      'Example dialogues showing character style (optional)';

  @override
  String get worldBookTitle => 'World Book';

  @override
  String get worldBookSubtitle =>
      'Background knowledge injected when keywords are triggered';

  @override
  String get characterMemoryTitle => 'Character Memory';

  @override
  String get characterMemorySubtitle =>
      'Relationship dynamics and interaction memories between character and user';

  @override
  String get addTooltip => 'Add';

  @override
  String get constantBadge => 'Constant';

  @override
  String worldEntryFallbackName(Object index) {
    return 'Entry $index';
  }

  @override
  String keywordsPrefix(Object keys) {
    return 'Keywords: $keys';
  }

  @override
  String memoryFallbackName(Object index) {
    return 'Memory $index';
  }

  @override
  String get addWorldEntry => 'Add World Book Entry';

  @override
  String get editWorldEntry => 'Edit World Book Entry';

  @override
  String get commentTitleLabel => 'Comment / Title';

  @override
  String get entryDescriptionHint => 'Entry description (optional)';

  @override
  String get triggerKeywordsLabel => 'Trigger Keywords';

  @override
  String get triggerKeywordsHint => 'Comma-separated, e.g.: magic, spell';

  @override
  String get contentLabel => 'Content';

  @override
  String get worldEntryContentHint =>
      'Background knowledge injected when keywords trigger';

  @override
  String get enabledCheckbox => 'Enabled';

  @override
  String get addMemory => 'Add Memory';

  @override
  String get editMemory => 'Edit Memory';

  @override
  String get memoryLabelField => 'Label';

  @override
  String get memoryLabelHint => 'Unique identifier, e.g.: name preference';

  @override
  String get memoryContentHint => 'Memory content';

  @override
  String get salienceLabel => 'Salience: ';

  @override
  String get labelCannotBeEmpty => 'Label cannot be empty';

  @override
  String importSuccess(Object name) {
    return '$name imported successfully';
  }

  @override
  String importFailed(Object error) {
    return 'Import failed: $error';
  }

  @override
  String get supportedFormats => 'Supported Formats';

  @override
  String get tavernImportDescription =>
      '• SillyTavern V2 character cards (.json)\n• PNG images with embedded cards (.png)\n\nFields like persona, world book, etc. will be automatically mapped to Segunda Mente character format.';

  @override
  String get pickCharacterFile => 'Pick Character File';

  @override
  String get repickFile => 'Pick Another File';

  @override
  String get personaSettingSection => 'Persona';

  @override
  String get systemPromptSection => 'System Prompt';

  @override
  String worldEntriesCount(Object count) {
    return 'World Book: $count entries';
  }

  @override
  String fileLabel(Object filename) {
    return 'File: $filename';
  }

  @override
  String conflictWarning(Object names) {
    return 'Character with same name already exists: $names. Importing will create a new character without overwriting existing ones.';
  }

  @override
  String get setPrimaryCompanionTitle => 'Set as Primary Companion';

  @override
  String get setPrimaryCompanionSubtitle =>
      'Automatically set as your primary companion after import';

  @override
  String get confirmImport => 'Confirm Import';

  @override
  String get chatBackground => 'Chat Background';

  @override
  String get chooseChatBackgroundImage => 'Choose background image';

  @override
  String get earlyUpdateSettingsTitle => 'App updates';

  @override
  String get earlyUpdateSettingsDesc =>
      'Check the public GitHub repository for a newer matching Android build and download its APK.';

  @override
  String get earlyUpdateUnsupported =>
      'App updates are only available on Android Stable and Early builds.';

  @override
  String get earlyUpdateAutoCheckTitle => 'Auto check for updates';

  @override
  String get earlyUpdateAutoCheckDesc =>
      'Check at startup at most once every 12 hours.';

  @override
  String get earlyUpdateWifiOnlyTitle => 'Download on Wi-Fi only';

  @override
  String get earlyUpdateWifiOnlyDesc =>
      'Skip update downloads while using mobile data.';

  @override
  String get earlyUpdateAutoInstallTitle => 'Auto download and install';

  @override
  String get earlyUpdateAutoInstallDesc =>
      'When a new build is found, download it and open the Android installer automatically.';

  @override
  String get earlyUpdateCheckNow => 'Check now';

  @override
  String get earlyUpdateChecking => 'Checking GitHub releases...';

  @override
  String get earlyUpdateSkippedMobile =>
      'Skipped because Wi-Fi-only downloads are enabled.';

  @override
  String get earlyUpdateNoUpdate =>
      'You already have the latest supported build.';

  @override
  String earlyUpdateFound(Object version) {
    return 'Version $version is available.';
  }

  @override
  String get earlyUpdateDownloadAndInstall => 'Download and install';

  @override
  String get earlyUpdateDownloadInProgress => 'Downloading update...';

  @override
  String earlyUpdateDownloadingPercent(Object percent) {
    return 'Downloading update: $percent%';
  }

  @override
  String get earlyUpdateDownloadReadyToInstall =>
      'Update package downloaded. Ready to install.';

  @override
  String get earlyUpdateInstallDownloadedPackage =>
      'Install downloaded package';

  @override
  String get earlyUpdateClearDownloadedPackage => 'Clear downloaded package';

  @override
  String get earlyUpdateClearDownloadedPackageSuccess =>
      'Downloaded update package cleared.';

  @override
  String get earlyUpdateInstallStarted => 'Android installer opened.';

  @override
  String get earlyUpdateInstallPermissionRequired =>
      'Allow Segunda Mente to install unknown apps, then tap download and install again.';

  @override
  String earlyUpdateLastChecked(Object time) {
    return 'Last checked: $time';
  }

  @override
  String earlyUpdateCheckFailed(Object error) {
    return 'Update check failed: $error';
  }

  @override
  String get earlyUpdateDialogTitle => 'App update available';

  @override
  String get earlyUpdateReleaseNotes => 'Release notes';

  @override
  String get dismissAllNotifications => 'Clear all';

  @override
  String get dismissByType => 'Clear by type';

  @override
  String get dismissTypeSystemAction => 'Reminders & events';

  @override
  String get dismissTypeClarification => 'Clarifications';

  @override
  String get dismissTypeCardUpdate => 'Card updates';

  @override
  String dismissedCount(Object count) {
    return '$count cleared';
  }

  @override
  String get dataImportTitle => 'Import files';

  @override
  String get dataImportSettingsDescription =>
      'Bring old files into Segunda Mente, then decide whether to organize them.';

  @override
  String get dataImportDescription =>
      'Choose old notes, exported records, documents, or ZIP archives. Segunda Mente saves a copy first and leaves the original files untouched. After import, you can decide whether Segunda Mente should help organize them.';

  @override
  String get dataImportSelectFiles => 'Choose files to import';

  @override
  String get dataImportImporting => 'Saving files...';

  @override
  String get dataImportQueueing => 'Queueing processing...';

  @override
  String get dataImportInProgressNotice =>
      'Please wait until the current import or queueing operation finishes.';

  @override
  String get dataImportSuccess => 'Files saved in Segunda Mente';

  @override
  String get dataImportOnlyStored => 'Files saved. No organization started.';

  @override
  String get dataImportQueued =>
      'Segunda Mente will organize this import in the background.';

  @override
  String get dataImportProcessTitle => 'Organize this import?';

  @override
  String dataImportProcessPrompt(Object count) {
    return 'You imported $count files. Choose whether Segunda Mente should organize them now, or just keep the originals.';
  }

  @override
  String get dataImportProcessKnowledgeBase => 'Organize into knowledge base';

  @override
  String get dataImportProcessKnowledgeBaseDesc =>
      'Best for documents, notes, project material, and references. Segunda Mente will extract useful information and group it for later use.';

  @override
  String get dataImportProcessTimelineCards => 'Create timeline records';

  @override
  String get dataImportProcessTimelineCardsDesc =>
      'Best for diaries, chat logs, activity history, and old exports. Segunda Mente will turn time-based content into records when it makes sense.';

  @override
  String get dataImportImpactNone =>
      'Segunda Mente will only keep these original files. No AI organization will start.';

  @override
  String get dataImportImpactKnowledgeBase =>
      'Segunda Mente will read these files and organize useful long-term information into the knowledge base. It will not proactively create timeline records.';

  @override
  String get dataImportImpactTimelineCards =>
      'Segunda Mente will read these files and create timeline records for life events or dated history when appropriate. It will not proactively organize the knowledge base.';

  @override
  String get dataImportImpactBoth =>
      'Segunda Mente will try to create timeline records and organize reusable information into the knowledge base. This is best for a complete personal archive.';

  @override
  String get dataImportFinish => 'Just save them';

  @override
  String get noImages => 'No images';

  @override
  String get noMessages => 'No messages';

  @override
  String get sketchContent => 'Sketch content';

  @override
  String get emptyFolder => 'Empty folder';

  @override
  String get usernameAlreadyTaken => 'Username already taken';

  @override
  String get registrationFailed => 'Registration failed';

  @override
  String get loginFailed => 'Login failed';

  @override
  String get paymentCreationFailed => 'Could not start payment';

  @override
  String get completePayment => 'Complete payment';

  @override
  String get commentReplyToYou => 'You';

  @override
  String get commentAuthorUser => 'User';

  @override
  String get commentAuthorAi => 'AI';

  @override
  String get authorizationCancelled => 'Authorization cancelled';

  @override
  String timelineWeekNumberLabel(Object week) {
    return 'Week $week';
  }

  @override
  String get timelineWeekLabel => 'Week';

  @override
  String get eventCardDefaultTitle => 'Event';

  @override
  String get memoryNoLongTermYet => 'No long-term memories yet.';

  @override
  String get memoryNoRecentBuffer => 'No recent memories in buffer.';

  @override
  String get memoryGeneralSubject => 'General';

  @override
  String get debugging => 'Debugging';

  @override
  String get agentStates => 'Agent States';

  @override
  String get logLevel => 'Level: ';

  @override
  String taskIdLabel(Object id) {
    return 'ID: $id';
  }

  @override
  String taskBizIdLabel(Object bizId) {
    return 'BizID: $bizId';
  }

  @override
  String taskStatusLabel(Object status) {
    return 'Status: $status';
  }

  @override
  String taskScheduledLabel(Object date) {
    return 'Scheduled: $date';
  }

  @override
  String taskCompletedLabel(Object date) {
    return 'Completed: $date';
  }

  @override
  String get oauthCouldNotLaunchBrowser => 'Could not launch browser for OAuth';

  @override
  String get authorizationTimedOut => 'Authorization timed out';

  @override
  String get sendLeavesDeviceTitle => 'This text leaves the phone';

  @override
  String get noTimestampsFound => 'No timestamps found';

  @override
  String get pdfImportUnsupported => 'PDF is not imported';

  @override
  String get importTranscriptFile => 'Import transcript';

  @override
  String get openSessionReport => 'Open report';

  @override
  String get sessionReportTitle => 'Session report';

  @override
  String get reportKindFree => 'Free';

  @override
  String get reportKindMeeting => 'Meeting';

  @override
  String get reportKindBrainstorm => 'Brainstorm';

  @override
  String get reportKindJournal => 'Journal';

  @override
  String get reportKindStudy => 'Study';

  @override
  String get reportKindCustom => 'Custom';

  @override
  String get reportCustomName => 'Report name';

  @override
  String get reportGenerate => 'Generate draft';

  @override
  String get reportGenerateModel => 'Generate with the model';

  @override
  String get reportModelFallback =>
      'The model did not answer validly; the local draft was used.';

  @override
  String get reportModelConfirmBody =>
      'This session\'s text will be sent to the configured model to organize the report. Nothing is sent without your confirmation.';

  @override
  String get reportConfidenceHigh =>
      'High confidence: exact quote, owner and due date stated';

  @override
  String get reportConfidenceMedium =>
      'Medium confidence: exact quote, but owner or due date is missing';

  @override
  String get reportConfidenceLow =>
      'Low confidence: the quote is too short to prove the item';

  @override
  String reportDuplicateOf(Object id) {
    return 'Possible duplicate of $id. Nothing was removed; you decide.';
  }

  @override
  String get reportAmbiguousDueTitle => 'Date is not exact';

  @override
  String reportAmbiguousDueBody(Object due) {
    return 'The due date \"$due\" is not an exact date. Confirm the task like this, or go back and edit it?';
  }

  @override
  String get reportAmbiguousDueConfirm => 'Confirm as is';

  @override
  String get todoTitle => 'To-do list';

  @override
  String get todoTabToday => 'Today';

  @override
  String get todoTabUpcoming => 'Upcoming';

  @override
  String get todoTabOverdue => 'Overdue';

  @override
  String todoOverdueTabSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Overdue, $count tasks',
      one: 'Overdue, $count task',
    );
    return '$_temp0';
  }

  @override
  String get todoTabAll => 'All';

  @override
  String get todoEmptyAll => 'No tasks yet.';

  @override
  String get todoPhotoFromGallery => 'Choose photo from gallery';

  @override
  String get todoPhotoFromCamera => 'Take photo';

  @override
  String get todoPhotoOpen => 'Open photo';

  @override
  String get todoPhotoRemove => 'Remove photo';

  @override
  String todoPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '$count photo',
    );
    return '$_temp0';
  }

  @override
  String get todoPhotoSaveFailed => 'Could not save the photo.';

  @override
  String get todoTabCompleted => 'Completed';

  @override
  String get todoSearchHint => 'Search all tasks';

  @override
  String get todoSearchResultsHeader => 'Search results';

  @override
  String todoSearchResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '# tasks across all tabs',
      one: '# task across all tabs',
    );
    return '$_temp0';
  }

  @override
  String get todoSearchStart => 'Type to search all tasks.';

  @override
  String get todoNoResults => 'No item matches this search.';

  @override
  String get todoPriorityFilterTitle => 'Filter by priority';

  @override
  String get todoFilterAll => 'All priorities';

  @override
  String get todoFilterClear => 'Clear filter';

  @override
  String get todoPriorityLabel => 'Priority';

  @override
  String get todoPriorityLow => 'Low';

  @override
  String get todoPriorityNormal => 'Normal';

  @override
  String get todoPriorityHigh => 'High';

  @override
  String get todoPriorityUrgent => 'Urgent';

  @override
  String get todoStatusToday => 'Today';

  @override
  String get todoStatusUpcoming => 'Upcoming';

  @override
  String get todoStatusOverdue => 'Overdue';

  @override
  String get todoStatusCompleted => 'Completed';

  @override
  String get todoStatusNoDate => 'No date';

  @override
  String get todoUndatedSection => 'No date';

  @override
  String get todoEmptyToday => 'No tasks for today.';

  @override
  String get todoEmptyUpcoming => 'No upcoming tasks.';

  @override
  String get todoLoadFailed => 'Could not load tasks.';

  @override
  String get todoDeleted => 'Task deleted';

  @override
  String get todoUndo => 'Undo';

  @override
  String get cardTasksTitle => 'Tasks in this record';

  @override
  String get cardTasksNoDate => 'no date';

  @override
  String cardTasksAddButton(int count) {
    return 'Add $count to Todo';
  }

  @override
  String get cardTasksCheckOne => 'Check a task';

  @override
  String get cardTasksNotNow => 'Not now';

  @override
  String cardTasksInTodo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks in Todo',
      one: '1 task in Todo',
    );
    return '$_temp0';
  }

  @override
  String get cardTasksOpen => 'Open';

  @override
  String cardTasksAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks added',
      one: '1 task added',
    );
    return '$_temp0';
  }

  @override
  String get todoSeriesActive => 'Series active';

  @override
  String todoSeriesNext(Object date) {
    return 'Next: $date';
  }

  @override
  String get todoTaskActions => 'Task actions';

  @override
  String get todoSubtasksTitle => 'Subtasks';

  @override
  String get todoSubtaskHint => 'New subtask';

  @override
  String get todoSubtaskAdd => 'Add subtask';

  @override
  String get todoSubtaskRemove => 'Remove subtask';

  @override
  String get todoMarkDone => 'Complete task';

  @override
  String get todoReopenTask => 'Reopen task';

  @override
  String get todoAdd => 'Add task';

  @override
  String get todoEdit => 'Edit task';

  @override
  String get todoTextHint => 'What needs to be done';

  @override
  String get todoSave => 'Save';

  @override
  String get todoProposalHeading => 'Task suggestion';

  @override
  String get todoProposalReview => 'Review and add';

  @override
  String get todoProposalReviewTitle => 'Review task suggestion';

  @override
  String get todoProposalConfirm => 'Confirm and add';

  @override
  String get todoProposalDateUnclear => 'The AI could not resolve this date.';

  @override
  String get todoProposalTimeUnclear => 'The AI could not resolve this time.';

  @override
  String get todoProposalUseNoDate => 'Keep without a date';

  @override
  String get todoProposalUseNoTime => 'Keep without a time';

  @override
  String get todoProposalDateMustResolve =>
      'Choose a date or confirm that the task will have no date.';

  @override
  String get todoProposalTimeMustResolve =>
      'Choose a time or confirm that the task will have no time.';

  @override
  String get todoProposalNoDate => 'No date set';

  @override
  String get todoProposalAdded => 'Added to Todo.';

  @override
  String get todoProposalDeleted =>
      'This proposal already created a task that was deleted.';

  @override
  String get todoProposalSaveFailed => 'Could not add the task. Try again.';

  @override
  String todoProposalAlertHint(int minutes) {
    return 'Default alert: $minutes min before';
  }

  @override
  String get todoAlarmChannelName => 'Task reminders';

  @override
  String get todoAlarmChannelDescription =>
      'Time-sensitive reminders for your Todo tasks.';

  @override
  String get todoAlarmNotificationTitle => 'Task reminder';

  @override
  String todoAlarmNotificationBody(String task, String time) {
    return '$task · due at $time';
  }

  @override
  String get todoAlarmSnoozeAction => 'Snooze 10 min';

  @override
  String get todoAlarmCompleteAction => 'Complete';

  @override
  String get todoAlarmOpenAction => 'Open';

  @override
  String get todoAlarmNotificationsDenied =>
      'Task notifications are off. Turn them on to receive reminders.';

  @override
  String get todoAlarmExactDenied =>
      'Exact alarms are off. Task reminders are not guaranteed.';

  @override
  String get todoAlarmBothDenied =>
      'Notifications and exact alarms are off. Task reminders are not guaranteed.';

  @override
  String get todoAlarmUnavailable =>
      'Task alarm permissions could not be checked. Reminders are not guaranteed.';

  @override
  String get todoAlarmConfigure => 'Configure';

  @override
  String todoLegacyFileDamaged(String fileName) {
    return 'The old task file was damaged and was kept as $fileName.';
  }

  @override
  String get todoOpenSource => 'Source';

  @override
  String get todoSourceChanged =>
      'The report changed; check the source before relying on this copy.';

  @override
  String get todoAddFromReport => 'Add to to-do list';

  @override
  String get todoAdded => 'Added to the to-do list';

  @override
  String exportSavedTo(String path) {
    return 'Saved to $path';
  }

  @override
  String get documentCitationYou => 'your comment';

  @override
  String documentCitationFrom(String name) {
    return 'comment by $name';
  }

  @override
  String get reportUnconfirmed => 'Unconfirmed';

  @override
  String get reportApproved => 'Approved';

  @override
  String get reportDiscarded => 'Discarded';

  @override
  String get reportApprove => 'Approve';

  @override
  String get reportDiscard => 'Discard';

  @override
  String get reportEdit => 'Edit';

  @override
  String get reportEditTextLabel => 'Item text';

  @override
  String get reportEditAssigneeLabel => 'Assignee';

  @override
  String get reportEditDueLabel => 'Due date';

  @override
  String get reportEditReasonHint => 'Reason for change (optional)';

  @override
  String get reportRevisionsTitle => 'Revision history';

  @override
  String get reportRevisionsEmpty => 'No revisions recorded for this session';

  @override
  String get reportRevisionFieldText => 'Text modified';

  @override
  String get reportRevisionFieldStatus => 'Status modified';

  @override
  String get reportRevisionReasonLabel => 'Reason';

  @override
  String get reportSourceTitle => 'Source excerpt';

  @override
  String get reportSearchHint => 'Search items';

  @override
  String get reportDefinitiveTask => 'Definitive task';

  @override
  String get reportSectionSummary => 'Summary';

  @override
  String get reportSectionIdea => 'Ideas';

  @override
  String get reportSectionOpportunity => 'Opportunities';

  @override
  String get reportSectionDecision => 'Decisions';

  @override
  String get reportSectionTask => 'Tasks';

  @override
  String get reportSectionFollowUp => 'Follow-ups';

  @override
  String get reportSectionQuestion => 'Questions';

  @override
  String get reportExportMarkdown => 'Markdown';

  @override
  String get reportExportPdf => 'PDF';

  @override
  String get reportExportDocx => 'DOCX';

  @override
  String get exportPdfNotTagged =>
      'The PDF is not tagged for screen readers. Use DOCX or Markdown for assistive reading.';

  @override
  String get exportPdfDraft => 'Draft PDF';

  @override
  String get reportImagesTitle => 'Images attached by you';

  @override
  String get reportImagesDisclaimer =>
      'These images are visual references only; they do not prove report items.';

  @override
  String get reportImagesUnavailable => 'No related image is available.';

  @override
  String reportImageSource(Object index, Object timestamp) {
    return 'Source: message $index $timestamp';
  }

  @override
  String get addToCalendarFailed => 'No calendar app could open the new event.';

  @override
  String get addAttachment => 'Attach';

  @override
  String get attachGallery => 'Gallery';

  @override
  String get attachNoVisionWarning =>
      'The model chosen for chat may not read images. Pick a vision model in AI models and services, or the photo will be ignored.';

  @override
  String get attachPdf => 'PDF';

  @override
  String get attachAudio => 'Audio';

  @override
  String get openSourceLicenses => 'Licenses';

  @override
  String get licenseLegalese =>
      'Free software under GPL-3.0. Fork of Memex (github.com/memex-lab/memex). Source: github.com/playertwo1/segundamente.';

  @override
  String get navMenu => 'Menu';

  @override
  String get navTimeline => 'Timeline';

  @override
  String get navKnowledge => 'Knowledge';

  @override
  String get navToday => 'Today';

  @override
  String get navTasks => 'Tasks';

  @override
  String get navJournal => 'Journal';

  @override
  String get navInbox => 'Inbox';

  @override
  String get horizonteTodayGreeting => 'Good to see you';

  @override
  String get horizonteTodaySubtitle => 'Your calm overview for the day.';

  @override
  String get horizonteTodayShortcutsLabel => 'QUICK ACCESS';

  @override
  String get horizonteTodayOpenJournal => 'Open journal';

  @override
  String get horizonteTodayOpenTasks => 'View tasks';

  @override
  String get horizonteTodayOpenCalendar => 'Open calendar';

  @override
  String get horizonteInboxFilterUnread => 'Unread';

  @override
  String get horizonteInboxFilterPersonas => 'Personas';

  @override
  String get horizonteInboxFilterPc => 'PC';

  @override
  String get horizonteInboxEmptyUnread =>
      'You\'re all caught up. No unread items right now.';

  @override
  String get horizonteInboxEmptyPersonas => 'No persona updates yet.';

  @override
  String get horizonteInboxEmptyPc => 'Nothing from your PC right now.';

  @override
  String get horizonteOrbitSyncInProgress => 'Sync in progress';

  @override
  String get tagTreeTitle => 'Tags';

  @override
  String get tagTreeEmpty =>
      'No tags yet. Tag a record with area/project to see the tree.';

  @override
  String get navChat => 'Chat';

  @override
  String get navProfile => 'Profile and settings';

  @override
  String get chatWithSegundaMente => 'Chat with Segunda Mente';

  @override
  String get captureButtonLabel => 'Capture';

  @override
  String get lockUnlockTitle => 'Unlock Segunda Mente';

  @override
  String get lockConfirmIdentity =>
      'Confirm your identity to see your records.';

  @override
  String get lockUseBiometrics => 'Use biometrics';

  @override
  String get lockUsePin => 'Use PIN';

  @override
  String get lockEnterPin => 'Enter your PIN';

  @override
  String lockWrongPin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wrong PIN · $count attempts left',
      one: 'Wrong PIN · $count attempt left',
    );
    return '$_temp0';
  }

  @override
  String get lockForgotPin => 'I forgot my PIN';

  @override
  String get lockForgotPinTitle => 'The PIN cannot be recovered';

  @override
  String get lockForgotPinBody =>
      'For security, the PIN cannot be reset here. If biometrics are on, use them to get in and change the PIN in Settings. Without biometrics, only clearing the app data in Android restores access, and that erases local records (restore a backup afterwards).';

  @override
  String get lockTempBlockedTitle => 'Access temporarily blocked';

  @override
  String get lockTempBlockedBody =>
      'Try again in a moment to protect your records.';

  @override
  String lockAvailableIn(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Access returns in $seconds seconds',
      one: 'Access returns in $seconds second',
    );
    return '$_temp0';
  }

  @override
  String get lockDeleteDigit => 'Delete digit';

  @override
  String get lockBack => 'Back';

  @override
  String get locationContextSubtitle =>
      'Use an approximate area to give your records context.';

  @override
  String get locationTestingTitle => 'Looking for an approximate position…';

  @override
  String get locationTestingHint => 'This can take a few seconds.';

  @override
  String get locationCancelTest => 'Cancel test';

  @override
  String get locationTestAgain => 'Test again';

  @override
  String get locationTestResultTitle => 'Test result';

  @override
  String get locationApproxNote =>
      'Approximate location is used only as context when turned on.';

  @override
  String get locationOsmLine => 'Map and search: OpenStreetMap';

  @override
  String get activityMenu => 'Activity';

  @override
  String get activityHeading => 'Background activity';

  @override
  String get activityUpdatedNow => 'Updated just now';

  @override
  String get activitySectionRunning => 'Running';

  @override
  String get activitySectionFailed => 'Failed';

  @override
  String activityStartedAgo(Object elapsed) {
    return 'started $elapsed ago';
  }

  @override
  String activityRetryProgress(int count, int max) {
    return 'Attempt $count of $max';
  }

  @override
  String get activityFailedBody => 'Could not finish.';

  @override
  String get activityEmptyTitle => 'No recent activity';

  @override
  String get activityEmptyBody =>
      'When Segunda Mente organizes records, you will see the progress here.';

  @override
  String get activityBackToTimeline => 'Back to the timeline';

  @override
  String get activityLoadFailed => 'Could not load the activity.';

  @override
  String get activityTaskAddRecord => 'Organize record';

  @override
  String get activityTaskChat => 'Reply in the conversation';

  @override
  String get activityTaskComment => 'Write a comment';

  @override
  String get activityTaskCharacter => 'Character activity';

  @override
  String get activityTaskOther => 'Background task';

  @override
  String get sendReviewTitle => 'Review before sending';

  @override
  String get sendNothingWithoutConfirm =>
      'Nothing is sent without your confirmation.';

  @override
  String get sendBack => 'Back';

  @override
  String get sendNow => 'Send now';

  @override
  String get globalSearchTitle => 'Search';

  @override
  String get globalSearchHint => 'Search everything';

  @override
  String get globalSearchRecent => 'Recent searches';

  @override
  String get globalSearchClearRecent => 'Clear recent';

  @override
  String get globalSearchResults => 'Results';

  @override
  String globalSearchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records',
      one: '$count record',
    );
    return '$_temp0';
  }

  @override
  String get globalSearchGroupCards => 'Cards';

  @override
  String get globalSearchGroupKnowledge => 'Knowledge';

  @override
  String get globalSearchNoResults => 'No records found';

  @override
  String get globalSearchNoResultsHint =>
      'Try other terms or check the spelling.';

  @override
  String get globalSearchClearQuery => 'Clear search';

  @override
  String get globalSearchOpen => 'Search';

  @override
  String get globalSearchFilterAll => 'All';

  @override
  String get globalSearchFilterTimeline => 'Timeline';

  @override
  String get globalSearchFilterKnowledge => 'Knowledge';

  @override
  String get globalSearchFilterHasPhoto => 'Has photo';

  @override
  String get globalSearchFilterHasAudio => 'Has audio';

  @override
  String get globalSearchFilterLast7Days => '7 days';

  @override
  String get globalSearchFilterLast30Days => '30 days';

  @override
  String get globalSearchFilterThisYear => 'This year';

  @override
  String get globalSearchFilterTags => 'Tags';

  @override
  String globalSearchFilterTagsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tags',
      one: '1 tag',
    );
    return '$_temp0';
  }

  @override
  String get globalSearchFilterTagSheetTitle => 'Filter by tags';

  @override
  String get globalSearchFilterTagEmpty => 'No tags available yet.';

  @override
  String get globalSearchFilterClearAll => 'Clear all';

  @override
  String get globalSearchFilterClearFilters => 'Clear filters';

  @override
  String globalSearchFilterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active filters',
      one: '$count active filter',
    );
    return '$_temp0';
  }

  @override
  String get globalSearchFilterNoResultsHint =>
      'No results match the active filters. Clear filters to see all matches.';

  @override
  String get globalSearchFilterGroupSemantics => 'Search filters';

  @override
  String knowledgeReaderMeta(int minutes) {
    return 'Knowledge · Markdown · $minutes min';
  }

  @override
  String get knowledgeReaderShare => 'Share';

  @override
  String demoStepProgress(int step) {
    return 'Step $step of 3';
  }

  @override
  String get demoContinue => 'Continue';

  @override
  String get guides => 'Guides';

  @override
  String get noGuidesSaved => 'No guides saved';

  @override
  String get userGuideTitle => 'User guide';

  @override
  String get selectedFiles => 'Selected files';

  @override
  String get plainTextFile => 'Text file · TXT';

  @override
  String get reorderInsights => 'Reorder';

  @override
  String get insightEmptyTitle => 'No insights yet';

  @override
  String get insightEmptyBody =>
      'Insights appear here on their own as you save records and the app finds patterns across them.';

  @override
  String get insightAnalyzeNow => 'Analyze now';

  @override
  String get insightAnalyzing => 'Analyzing your records…';

  @override
  String get insightAnalyzeFailed => 'Could not request the analysis.';

  @override
  String insightRunNoPattern(Object when, Object reason) {
    return 'Last analysis, $when: no pattern backed by two records. $reason';
  }

  @override
  String insightRunTooFew(Object when, Object count, Object min) {
    return 'Last analysis, $when: too few records to compare yet ($count of $min).';
  }

  @override
  String insightRunNoModel(Object when) {
    return 'Last analysis, $when: no model configured.';
  }

  @override
  String insightRunNoRecord(Object when) {
    return 'Last analysis, $when: no readable record to analyze.';
  }

  @override
  String insightRunSaved(Object when) {
    return 'Last analysis, $when: generated insights.';
  }

  @override
  String insightRunFailed(Object when) {
    return 'Last analysis, $when: did not finish. Try again.';
  }

  @override
  String get insightMapNoData => 'This insight has no locations to show yet.';

  @override
  String get viewActivity => 'View activity';

  @override
  String get pdfSendTitle => 'Send the PDF to be read?';

  @override
  String pdfSendBody(Object name) {
    return '\"$name\" leaves the phone and goes to the chat model you set up, which copies the text of each page. The original stays here and nothing is sent before you confirm.';
  }

  @override
  String get pdfSendButton => 'Send PDF';

  @override
  String pdfLargeBody(Object size) {
    return 'This file is $size MB and may be slow and cost more. Send it anyway?';
  }

  @override
  String get pdfReading => 'Reading the PDF…';

  @override
  String get pdfNoText =>
      'This PDF has no selectable text (it looks scanned). Nothing was saved.';

  @override
  String get pdfModelCannotRead =>
      'The active model cannot read PDFs. Use ChatGPT (Codex) in the settings.';

  @override
  String get importingTranscript => 'Importing transcript…';

  @override
  String get transcriptImportFailed => 'This transcript could not be saved.';

  @override
  String get markdownFileType => 'Markdown file';

  @override
  String sharePosterFormat(Object format) {
    return 'Current format: $format';
  }

  @override
  String sharePosterBranding(Object state) {
    return 'Branding: $state';
  }

  @override
  String get sharePosterVisible => 'shown';

  @override
  String get sharePosterHidden => 'hidden';

  @override
  String get sharedFromMemex => 'Shared from Segunda Mente';

  @override
  String get voiceStart => 'Record audio';

  @override
  String get voiceStop => 'Stop and transcribe';

  @override
  String get voiceRecording => 'Recording… tap the microphone to stop';

  @override
  String get voiceTranscribing => 'Transcribing…';

  @override
  String get voiceMicDenied =>
      'Microphone permission denied. Enable it in this app\'s settings.';

  @override
  String get voiceNothingHeard => 'No speech was recognised. Try again.';

  @override
  String get youLabel => 'You';

  @override
  String routineStreakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days streak',
      one: '$count day streak',
    );
    return '$_temp0';
  }

  @override
  String get topicsTitle => 'Topics and projects';

  @override
  String get topicsEmpty =>
      'No topic yet. Create one to group sessions that belong together.';

  @override
  String get topicNew => 'New topic';

  @override
  String get topicNameLabel => 'Name';

  @override
  String get topicIsProject => 'This is a project';

  @override
  String get topicKindProject => 'Project';

  @override
  String get topicKindTopic => 'Topic';

  @override
  String get topicRename => 'Rename';

  @override
  String get topicDeleteBody =>
      'The topic is deleted. The sessions stay as they are.';

  @override
  String get topicNameInvalid =>
      'Use a name that is not empty or already taken.';

  @override
  String get topicSessionsEmpty =>
      'No session yet. Import a transcript or start a chat first.';

  @override
  String get topicSessionsHint =>
      'Mark the sessions that belong to this topic.';

  @override
  String topicSessionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '$count session',
      zero: 'no sessions',
    );
    return '$_temp0';
  }

  @override
  String get savedViewsTitle => 'Saved views';

  @override
  String get savedViewsEmpty =>
      'No saved view yet. Create one with the tags a card must have all at once.';

  @override
  String get savedViewNew => 'New view';

  @override
  String get savedViewNameLabel => 'View name';

  @override
  String get savedViewPickTags =>
      'Mark the tags. A card needs all of them to appear.';

  @override
  String get savedViewInvalid =>
      'Use a name that is not empty or already taken, and mark at least one tag.';

  @override
  String get savedViewNoTags =>
      'No tags yet. Tags appear after your records get them.';

  @override
  String get savedViewDeleteBody =>
      'The view is deleted. Your records are not touched.';

  @override
  String get glossaryTitle => 'Term dictionary';

  @override
  String get glossaryEmpty =>
      'No term yet. Add names, acronyms and products so reports spell them right.';

  @override
  String get glossaryAddLabel => 'New term';

  @override
  String get glossaryAdd => 'Add';

  @override
  String glossaryCount(int count, int max) {
    return '$count of $max terms';
  }

  @override
  String get glossaryRejected =>
      'Not added: empty, repeated, more than one line, longer than 60 characters, or the list is full (50).';

  @override
  String get glossaryPreviewTitle => 'What the model receives';

  @override
  String get glossaryPreviewNone => 'Nothing is added to the request.';

  @override
  String glossaryRemove(String term) {
    return 'Remove $term';
  }

  @override
  String get correctionsTitle => 'Review corrections';

  @override
  String get correctionsEmpty =>
      'No correction to propose. Add names to the term dictionary and they are matched against this transcript.';

  @override
  String get correctionsHint =>
      'Mark the swaps you want. The original file never changes; new reports read the corrected text.';

  @override
  String get correctionsSave => 'Save corrections';

  @override
  String get correctionsSaved => 'Corrections saved.';

  @override
  String get correctionsRefused =>
      'A correction no longer fits the text and was not saved.';

  @override
  String get correctionsOpen => 'Review corrections';

  @override
  String get linkPreviewTitle => 'Link previews';

  @override
  String get linkPreviewDesc =>
      'Off by default. When on, the app opens the link address from this device to read the page title, so the site sees your network address. Local and private addresses are always refused.';

  @override
  String get semanticSearchTitle => 'Semantic search';

  @override
  String get semanticSearchDescription =>
      'Optional. Downloads about 127 MB once. Afterward, text and searches stay on this device; nothing is sent to a model.';

  @override
  String get semanticSearchStatusOff => 'Off';

  @override
  String semanticSearchStatusDownloading(int percent) {
    return 'Downloading the local model... $percent%';
  }

  @override
  String get semanticSearchStatusReady =>
      'Model ready. Searches run on this device.';

  @override
  String get semanticSearchStatusError =>
      'Could not prepare the model. Try again.';

  @override
  String get semanticSearchDeleteModel => 'Delete downloaded model';

  @override
  String get propLink => 'Has a link';

  @override
  String get propTask => 'Is a task';

  @override
  String get propOpenTask => 'Open task';

  @override
  String get propCode => 'Has code';

  @override
  String get savedViewPickProps => 'Or mark what the card must be:';

  @override
  String get threadDocsSection => 'Documents';

  @override
  String get threadDocCreate => 'Create document';

  @override
  String get threadDocCreateTitle =>
      'Create a document from this conversation?';

  @override
  String get threadDocCreateBody =>
      'The comments so far and the record text go to your chat model. Nothing is created before you confirm.';

  @override
  String get threadDocInstructionHint =>
      'What should it be? (proposal, summary...)';

  @override
  String get threadDocInstructionDefault =>
      'Put this conversation together in a document';

  @override
  String get threadDocPreparing => 'Preparing the document...';

  @override
  String threadDocVersion(Object n) {
    return 'Version $n';
  }

  @override
  String get threadDocByModel => 'Written by the model';

  @override
  String get threadDocByUser => 'Edited by you';

  @override
  String threadDocWarnings(Object list) {
    return 'Citations that could not be checked: $list';
  }

  @override
  String get threadDocOriginDeleted => 'The original record was deleted.';

  @override
  String get threadDocRevise => 'Ask for a change';

  @override
  String get threadDocReviseHint => 'e.g. change only the conclusion';

  @override
  String get threadDocEdit => 'Edit by hand';

  @override
  String get threadDocContentLabel => 'Document content';

  @override
  String get threadDocSaveVersion => 'Save as new version';

  @override
  String get threadDocStale =>
      'The document changed while you were editing. Reload it before saving again.';

  @override
  String get threadDocExport => 'Export this version';

  @override
  String get threadDocDelete => 'Delete document';

  @override
  String get threadDocDeleteMessage =>
      'Delete this document and all its versions? The record is not changed.';

  @override
  String get threadDocFailed => 'Could not finish. Try again.';

  @override
  String get threadDocRelatedFind => 'Find related records';

  @override
  String get threadDocRelatedNone => 'No related records found.';

  @override
  String get threadDocRelatedNote =>
      'Only the ticked records are sent to the model.';

  @override
  String threadDocLargePdf(Object size) {
    return 'The PDF is large ($size MB) and the AI has not read it yet. Sending it may take time and cost.';
  }

  @override
  String get threadDocLargePdfSend => 'Send PDF to the model';

  @override
  String get threadDocKeepTitle => 'This record has documents';

  @override
  String threadDocKeepBody(Object count) {
    return '$count document(s) were made from this record. Keep them, marked as \"original deleted\", or delete them together?';
  }

  @override
  String get threadDocKeepYes => 'Keep documents';

  @override
  String get threadDocKeepNo => 'Delete together';

  @override
  String get threadDocFromTextTitle => 'Create a document?';

  @override
  String get threadDocFromTextBody =>
      'It looks like you asked for a document. Create it from this conversation? Nothing is sent before you confirm.';

  @override
  String get threadDocFromTextYes => 'Create document';

  @override
  String get threadDocFromTextNo => 'Just comment';

  @override
  String get duplexTitle => 'Voice conversation';

  @override
  String get duplexOpen => 'Open voice conversation';

  @override
  String get duplexIntro =>
      'You speak, the assistant answers aloud. While it speaks the microphone is off; tap Interrupt to silence the answer and speak again. Audio stays in memory only and is not recorded; the text of the conversation goes to the chat history. The assistant only looks things up: it does not create or change records.';

  @override
  String get duplexRouteTranscriptionLocal => 'On this device';

  @override
  String get duplexRouteTranscriptionLocalDetail =>
      'Audio does not leave the phone.';

  @override
  String get duplexRouteSpeech => 'Answer voice';

  @override
  String get duplexRouteSpeechValue => 'Android system voice';

  @override
  String get duplexRouteSpeechDetail =>
      'The answer text is read by the speech engine configured on the phone.';

  @override
  String get duplexStart => 'Start conversation';

  @override
  String get duplexPause => 'Pause';

  @override
  String get duplexResume => 'Resume';

  @override
  String get duplexCancel => 'End';

  @override
  String get duplexStateIdle => 'Microphone off';

  @override
  String get duplexStateStarting => 'Opening the microphone…';

  @override
  String get duplexStateListening => 'Listening — microphone on';

  @override
  String get duplexStateThinking => 'Thinking — microphone on, audio discarded';

  @override
  String get duplexStateSpeaking => 'Speaking — microphone off';

  @override
  String get duplexInterrupt => 'Interrupt and speak';

  @override
  String get duplexStatePaused => 'Paused — microphone off';

  @override
  String get duplexHeard => 'You said';

  @override
  String get duplexReply => 'Answer';

  @override
  String get duplexErrorFailed =>
      'The voice conversation stopped because of an error. The microphone was turned off.';

  @override
  String get todoShortcutsTitle => 'Todo shortcuts';

  @override
  String get todoShortcutsDescription =>
      'Choose the date and time shortcuts shown when scheduling a task.';

  @override
  String get todoShortcutsDaysTitle => 'Day shortcuts';

  @override
  String get todoShortcutsTimesTitle => 'Time shortcuts';

  @override
  String get todoShortcutsAlertTitle => 'Default alert';

  @override
  String get todoShortcutsTimezone => 'Time zone';

  @override
  String get todoShortcutsTimezoneValue => 'America/Sao_Paulo';

  @override
  String get todoShortcutToday => 'Today';

  @override
  String get todoShortcutTomorrow => 'Tomorrow';

  @override
  String get todoShortcutInThreeDays => 'In 3 days';

  @override
  String get todoShortcutNextMonday => 'Next week';

  @override
  String get todoNoTime => 'No time: day task, no alarm.';

  @override
  String get todoTimeRequiresDate => 'Choose a date before setting a time.';

  @override
  String get todoTimeInvalid => 'Enter the time as HH:mm.';

  @override
  String get todoRepeatNone => 'Does not repeat';

  @override
  String get todoRepeatDaily => 'Daily';

  @override
  String get todoRepeatWeekly => 'Weekly';

  @override
  String get todoRepeatMonthly => 'Monthly';

  @override
  String get todoMonthlyDayRule =>
      'If the day does not exist in a month, use its last day.';

  @override
  String get todoRepeatRequiresDate =>
      'Choose a date shortcut or enter a valid date before saving a repeating task.';

  @override
  String todoShortcutsAlertBefore(Object minutes) {
    return '$minutes min before';
  }

  @override
  String get todoShortcutsAlertAtTime => 'At the task time';

  @override
  String get todoShortcutsLoadFailed => 'Could not load Todo shortcuts.';

  @override
  String get todoShortcutsSaveFailed => 'Could not save Todo shortcuts.';

  @override
  String get todoRetry => 'Try again';

  @override
  String get floatingOpenInApp => 'Open in app';

  @override
  String get floatingListening => 'Listening';

  @override
  String get floatingListeningHint =>
      'The message sends itself when speech ends.';

  @override
  String get floatingMicDenied =>
      'Microphone permission denied. Use the keyboard.';

  @override
  String get floatingModelMissing =>
      'Download the voice model to talk. Use the keyboard for now.';

  @override
  String get floatingListenFailed =>
      'Could not listen right now. Use the keyboard.';

  @override
  String get floatingCaptureNoteTitle => 'Note';

  @override
  String get floatingCapturePhotoTitle => 'Photo';

  @override
  String get floatingCapturePasteTitle => 'Paste';

  @override
  String get floatingCaptureTextHint => 'Write what to keep';

  @override
  String get floatingCapturePhotoTextHint => 'Optional text';

  @override
  String get floatingCaptureSave => 'Save';

  @override
  String get floatingCaptureCamera => 'Camera';

  @override
  String get floatingCaptureGallery => 'Gallery';

  @override
  String get floatingCapturePasteEmpty =>
      'Nothing to paste. Copy some text and try again.';

  @override
  String get floatingCaptureSaveFailed =>
      'Could not save right now. Try again.';

  @override
  String get lumenPairingTitle => 'Lumen Pairing';

  @override
  String get lumenPairingSubtitle =>
      'Link your phone to Lumen on desktop via QR Code';

  @override
  String get lumenPairingStatusUnpaired => 'Not paired';

  @override
  String lumenPairingStatusPaired(String desktopName) {
    return 'Paired with $desktopName';
  }

  @override
  String get lumenPairingStatusHintUnpaired =>
      'Scan the QR Code shown in Settings → Android phone in Lumen or paste the pairing link.';

  @override
  String get lumenPairingRelayLabel => 'Relay';

  @override
  String get lumenPairingLanHostLabel => 'Saved LAN address';

  @override
  String get lumenPairingDeviceIdLabel => 'This device ID';

  @override
  String get lumenPairingScanQr => 'Scan QR Code';

  @override
  String get lumenPairingPasteLink => 'Paste pairing link';

  @override
  String get lumenPairingRepair => 'Pair again';

  @override
  String get lumenPairingUnlink => 'Unlink';

  @override
  String get lumenPairingPasteDialogTitle => 'Paste pairing link';

  @override
  String get lumenPairingPasteHint => 'coucou://pair?v=1&...';

  @override
  String get lumenPairingConfirm => 'Pair';

  @override
  String get lumenPairingUnlinkConfirmTitle => 'Unlink from Lumen?';

  @override
  String get lumenPairingUnlinkConfirmBody =>
      'The current mailbox will be revoked on the relay and this device will stop syncing until a new QR Code is scanned.';

  @override
  String get lumenPairingPairedSuccess => 'Successfully paired with Lumen.';

  @override
  String get lumenPairingUnlinkedSuccess =>
      'Device unlinked and mailbox revoked.';

  @override
  String get lumenPairingUnlinkedLocalOnlyWarning =>
      'Unlinked on this device. Could not reach the relay right now; use \'Pair again\' on your PC if needed.';

  @override
  String get lumenPairingInvalidQrError => 'Invalid pairing code or link.';

  @override
  String get lumenPairingScannerTitle =>
      'Point the camera at the Lumen QR Code';

  @override
  String get lumenPairingLoading => 'Loading pairing status...';

  @override
  String get todoSyncSavedOnDevice => 'Saved on device';

  @override
  String get todoSyncSynced => 'Synced';

  @override
  String get todoSyncSyncing => 'Syncing…';

  @override
  String get todoSyncError => 'Saved on device · sync failed';

  @override
  String get todoSyncRevoked => 'Saved on device · pairing revoked';

  @override
  String get todoSyncOffline => 'Saved on device · offline';

  @override
  String todoSyncPendingChanges(int count) {
    return 'Saved on device · $count pending sync';
  }

  @override
  String get todoSyncNowButton => 'Sync now';

  @override
  String todoSyncLastSuccess(String time) {
    return 'Last synced at $time';
  }

  @override
  String get todoConflictBannerTitle => 'Edit conflict detected';

  @override
  String get todoConflictBannerSubtitle =>
      'This task was edited here and on Lumen (PC). Choose which text to keep.';

  @override
  String get todoConflictLocalLabel => 'On this device';

  @override
  String get todoConflictRemoteLabel => 'On Lumen (PC)';

  @override
  String get todoConflictKeepLocal => 'Keep from this device';

  @override
  String get todoConflictUseRemote => 'Use from PC';

  @override
  String get todoTextRequired => 'Enter what needs to be done.';

  @override
  String get todoFilterEmpty => 'No tasks match this priority.';

  @override
  String get todoNewTask => 'New task';

  @override
  String get todoEditorDate => 'Date';

  @override
  String get todoEditorTime => 'Time';

  @override
  String get todoAlertNone => 'No early alert';

  @override
  String get todoAlertOneHourBefore => '1 hour before';

  @override
  String get todoAlertOneDayBefore => '1 day before';

  @override
  String todoAlertHoursBefore(int hours) {
    return '$hours hours before';
  }

  @override
  String get todoAlertCustom => 'Custom';

  @override
  String get todoAlertPageTitle => 'Early alert';

  @override
  String get todoAlertUnitMinutes => 'minutes';

  @override
  String get todoAlertUnitHours => 'hours';

  @override
  String get todoAlertDone => 'Done';

  @override
  String get todoInOneHour => 'In 1 hour';

  @override
  String get todoInTwoHours => 'In 2 hours';

  @override
  String get todoClearDate => 'Remove date';

  @override
  String get todoClearTime => 'Remove time';

  @override
  String get todoClearText => 'Clear text';

  @override
  String get todoRepeatSummaryDaily => 'Every day';

  @override
  String todoRepeatSummaryWeekly(String days) {
    return 'Every $days';
  }

  @override
  String todoRepeatSummaryWeeklyOne(String day) {
    return 'Every $day';
  }

  @override
  String get todoRepeatSummaryMonthly => 'Every month';

  @override
  String get activeAssistantTitle => 'Active Assistant';

  @override
  String get activeAssistantMorningBriefing => 'Morning Briefing';

  @override
  String get activeAssistantAfternoonBriefing => 'Afternoon Briefing';

  @override
  String get activeAssistantSilenceToday => 'Silence today';

  @override
  String get activeAssistantClearSilence => 'Clear silence';

  @override
  String get activeAssistantSilencedNotice =>
      'Assistant is silenced right now.';

  @override
  String get activeAssistantDismiss => 'Dismiss';

  @override
  String get activeAssistantSettingsTitle => 'Active Assistant settings';

  @override
  String get activeAssistantSettingsDescription =>
      'Configure briefings, stalled task nudges, and persona suggestions.';

  @override
  String get activeAssistantMorningLabel => 'Morning briefing';

  @override
  String get activeAssistantAfternoonLabel => 'Afternoon briefing';

  @override
  String get activeAssistantStalledSection => 'Stalled tasks';

  @override
  String activeAssistantStalledDays(int days) {
    return '${days}d stalled';
  }

  @override
  String get activeAssistantStalledThresholdLabel =>
      'Days before a task is considered stalled';

  @override
  String get activeAssistantStalledDoToday => 'Do today';

  @override
  String get activeAssistantStalledSnooze => 'Snooze reminder';

  @override
  String get activeAssistantPersonaSection => 'Persona suggestions';

  @override
  String get activeAssistantPersonaSuggestionsLabel =>
      'Persona task suggestions';

  @override
  String get activeAssistantPersonaDailyLimitLabel => 'Daily suggestion limit';

  @override
  String get activeAssistantQuietHoursLabel => 'Quiet hours';

  @override
  String get activeAssistantQuietHoursStart => 'Quiet hours start';

  @override
  String get activeAssistantQuietHoursEnd => 'Quiet hours end';

  @override
  String get activeAssistantOverdueGroup => 'Overdue';

  @override
  String get activeAssistantCommitmentsGroup => 'Today\'s commitments';

  @override
  String get activeAssistantPrioritiesGroup => 'Priorities';

  @override
  String get activeAssistantEmptyState =>
      'All caught up! No active briefings, stalled tasks, or suggestions.';

  @override
  String activeAssistantSummaryBanner(int count) {
    return '$count assistant update(s)';
  }

  @override
  String get mediaLibraryTitle => 'Media library';

  @override
  String get mediaLibrarySubtitle => 'Saved photos, PDFs, and audios';

  @override
  String get mediaLibraryFilterAll => 'All';

  @override
  String get mediaLibraryFilterPhotos => 'Photos';

  @override
  String get mediaLibraryFilterPdfs => 'PDFs';

  @override
  String get mediaLibraryFilterAudios => 'Audios';

  @override
  String get mediaLibrarySearchHint => 'Search by file or record...';

  @override
  String get mediaLibraryEmpty => 'No photos, PDFs, or audios saved yet.';

  @override
  String get mediaLibraryNoMatches => 'No items match the current filter.';

  @override
  String get mediaLibraryOpenRecord => 'Open record';

  @override
  String get mediaLibraryShare => 'Share';

  @override
  String mediaLibraryPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String mediaLibraryItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String activeAssistantStalledMany(int count) {
    return '$count stalled tasks';
  }

  @override
  String get activeAssistantNotifPermissionHint =>
      'Active Assistant notices use their own channel. If they are blocked, turn notifications on in Android settings. The task list stays either way.';

  @override
  String get activeAssistantMissingItem =>
      'That notice is no longer in the Active Assistant. The list is open instead.';

  @override
  String get googleAgendaTitle => 'Google Agenda';

  @override
  String get googleAgendaCalendarName => 'primary';

  @override
  String get googleAgendaNotConfigured =>
      'Google Agenda is not configured on this phone yet. The owner\'s Google project has to allow this Android app. That setup stays out of the repository.';

  @override
  String get googleAgendaNotConnected => 'Not connected.';

  @override
  String get googleAgendaReconnect => 'Reconnect Google Agenda.';

  @override
  String get googleAgendaOffline => 'No connection to Google Agenda.';

  @override
  String get googleAgendaEmpty => 'No events.';

  @override
  String get googleAgendaConnect => 'Connect';

  @override
  String get googleAgendaDisconnect => 'Disconnect';

  @override
  String get reminderDiagnosisTitle => 'Reminder check';

  @override
  String get reminderNotificationsLabel => 'Notifications';

  @override
  String get reminderChannelLabel => 'Task reminders channel';

  @override
  String get reminderExactLabel => 'Exact alarms';

  @override
  String get reminderStateOn => 'On';

  @override
  String get reminderStateOff => 'Off';

  @override
  String get reminderStateUnverified => 'Could not check';

  @override
  String get reminderUnsupported => 'This device cannot show reminder state.';

  @override
  String get reminderGuideReady => 'Reminders can be scheduled.';

  @override
  String get reminderGuideNotifications =>
      'Turn on notifications for this app.';

  @override
  String get reminderGuideChannel => 'Turn on the Task reminders channel.';

  @override
  String get reminderGuideExact =>
      'Turn on exact alarms so a real reminder can fire on time.';

  @override
  String get reminderGuideApproximate =>
      'Reminders are active in approximate mode. Turn on exact alarms so they fire on time.';

  @override
  String get reminderSyncFailed =>
      'Sync failed. A task is not marked as received unless this phone already has it.';

  @override
  String get reminderOriginLocal => 'Local task';

  @override
  String get reminderOriginReceived => 'Received from the other device';

  @override
  String get reminderScheduleNone => 'No alarm scheduled';

  @override
  String get reminderScheduleUnverified => 'Could not check the alarm';

  @override
  String reminderScheduleAt(String time) {
    return 'Alarm scheduled for $time';
  }

  @override
  String get reminderInTray => 'Notification is in the tray';

  @override
  String get reminderNotInTray => 'Notification is not in the tray';

  @override
  String get reminderTrayUnverified => 'Could not check the tray';

  @override
  String get reminderTestButton => 'Test reminder';

  @override
  String get reminderTestCancel => 'Cancel test';

  @override
  String get reminderTestPosted => 'Test notice posted. It is not a task.';

  @override
  String get reminderTestBlocked =>
      'Test notice blocked. Turn on notifications and the Task reminders channel.';

  @override
  String get reminderTestUnverified =>
      'Could not verify whether the test notice was posted.';

  @override
  String get reminderTestUnsupported =>
      'This device does not support reminder tests.';

  @override
  String get reminderTestTitle => 'Reminder test';

  @override
  String get reminderTestBody => 'Synthetic notice. This is not a task.';

  @override
  String get activeAssistantEditAction => 'Edit';

  @override
  String get todoNotificationCompleted => 'Task completed.';

  @override
  String get todoNotificationAlreadyCompleted =>
      'This task is already completed.';

  @override
  String get todoNotificationUnavailable =>
      'This task was deleted or is no longer available.';

  @override
  String get todoNotificationCompleteFailed => 'Could not complete the task.';

  @override
  String get todoNotificationSnoozed => 'Reminder snoozed for 10 min.';

  @override
  String get todoNotificationSnoozeFailed => 'Could not snooze the reminder.';

  @override
  String get todoTodayTimedSection => 'Scheduled time';

  @override
  String get todoTodayUntimedSection => 'Anytime';

  @override
  String get todoTodayReviewUndated => 'Review';

  @override
  String get todoUpcomingNextWeek => 'Next 7 days';

  @override
  String get todoUpcomingLaterSection => 'Later';

  @override
  String get todoUpcomingGoToday => 'Go to Today';

  @override
  String get todoMoreMenuTooltip => 'More options';

  @override
  String get todoFilterOriginLabel => 'Origin';

  @override
  String get todoFilterOriginAll => 'All origins';

  @override
  String get todoFilterOriginSource => 'From entry';

  @override
  String get todoFilterOriginManual => 'Manual';

  @override
  String todoFilterEmptyDetail(String filters) {
    return 'No tasks match the filter: $filters.';
  }

  @override
  String get todoStatusLabel => 'Status';

  @override
  String get todoSourceOriginLabel => 'Origin';

  @override
  String todoTodayTabOverdueSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Today, $count overdue tasks',
      one: 'Today, $count overdue task',
    );
    return '$_temp0';
  }

  @override
  String todoTodayTabOverdueTotalSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Today, $count overdue tasks in total',
      one: 'Today, $count overdue task in total',
    );
    return '$_temp0';
  }

  @override
  String todoSectionHeaderWithCount(String title, int count) {
    return '$title · $count';
  }

  @override
  String todoSectionCountSuffix(int count) {
    return ' · $count';
  }

  @override
  String todoUpcomingTomorrowHeader(String tomorrow, String date) {
    return '$tomorrow · $date';
  }

  @override
  String get todoInlineSeparator => ' · ';

  @override
  String get todoDetailCompleteAction => 'Complete';

  @override
  String get todoDetailReopenAction => 'Reopen';

  @override
  String get todoDetailReopenFailed => 'Could not reopen the task.';

  @override
  String get activeAssistantRescheduleTitle => 'Move due date to today?';

  @override
  String get activeAssistantRescheduleFromLabel => 'From';

  @override
  String get activeAssistantRescheduleToLabel => 'To';

  @override
  String activeAssistantRescheduleChange(String from, String to) {
    return '$from → $to';
  }

  @override
  String get activeAssistantRescheduleConfirm => 'Move to today';

  @override
  String get todoQuickMoreOptions => 'More options';

  @override
  String get todoQuickDateChip => 'Date';

  @override
  String get todoQuickClearDate => 'No date';

  @override
  String todoQuickSuggestionApply(String date) {
    return 'Use date: $date';
  }

  @override
  String get todoQuickSuggestionDismiss => 'Dismiss date suggestion';

  @override
  String get todoEditorScheduleSection => 'Date and time';

  @override
  String get todoEditorReminderSection => 'Reminder';

  @override
  String get todoEditorRepeatSection => 'Repeat';

  @override
  String get todoEditorAdvancedSection => 'Advanced options';

  @override
  String get todoEditorAdvancedSummary => 'Priority and subtasks';

  @override
  String todoAlertOccurrenceNote(String date) {
    return 'Applies to this occurrence ($date) and kept for future occurrences in the series.';
  }

  @override
  String get activeAssistantPersonaSubtitle =>
      'New suggestions — nothing is added to your tasks until you confirm.';

  @override
  String get activeAssistantSuggestionAccept => 'Accept';

  @override
  String get activeAssistantSuggestionIgnore => 'Ignore';

  @override
  String get personaMessagesChannelName => 'Persona messages';

  @override
  String get personaDailyNotificationNeutralBody => 'You have a new message';

  @override
  String get personaDailyTitle => 'Daily message';

  @override
  String get personaDailyDesc =>
      'Sends at most one message per day at an approximate local time. Uses neutral text on the lock screen and does not require exact alarm permission.';

  @override
  String get personaDailyEnableLabel => 'Enable daily message';

  @override
  String get personaDailySenderLabel => 'Sender persona';

  @override
  String get personaDailyTimeLabel => 'Approximate local time';

  @override
  String get personaDailyNoEnabledPersona =>
      'Enable at least one persona to use daily messages.';

  @override
  String get personaDailyTestButton => 'Test notice';

  @override
  String get personaDailyTestSent =>
      'Test notice sent on the Persona messages channel.';

  @override
  String get personaDailyTestBlocked =>
      'Cannot send test notice while notifications or the channel are blocked.';

  @override
  String get personaDailyPermissionExplanationTitle =>
      'Allow persona notifications?';

  @override
  String get personaDailyPermissionExplanationBody =>
      'Notifications are used only to alert you when your chosen persona sends a daily message. Exact alarm permission is not requested.';

  @override
  String get personaDailyPermissionAllow => 'Allow notifications';

  @override
  String get personaDailyNotificationsBlocked =>
      'Android notifications are disabled for this app. Enable them to receive daily persona messages.';

  @override
  String personaDailyLastPosted(String date) {
    return 'Last notice posted on $date.';
  }

  @override
  String personaDailySavedNotNotified(String date) {
    return 'Message saved in chat on $date, but Android blocked the notification.';
  }

  @override
  String get personaDailyNoDeliveryYet => 'No daily message recorded yet.';

  @override
  String get personaDailyStateOffTitle => 'Routine off';

  @override
  String get personaDailyStateOffDesc =>
      'Test works without turning on the routine.';

  @override
  String get personaDailyStateNoPersonaTitle => 'No persona available';

  @override
  String get personaDailyStatePermissionDeniedTitle => 'Permission denied';

  @override
  String get personaDailyStateChannelBlockedTitle => 'Channel blocked';

  @override
  String personaDailyStateChannelBlockedDesc(String persona) {
    return 'Android blocked notices from $persona.';
  }

  @override
  String personaDailyStateScheduledTitle(String time) {
    return 'Next delivery at $time';
  }

  @override
  String personaDailyStateScheduledTodayDesc(String persona) {
    return '$persona will write today.';
  }

  @override
  String personaDailyStateScheduledTomorrowDesc(String persona) {
    return '$persona will write tomorrow.';
  }

  @override
  String get personaDailyLastMessageLabel => 'Last message';

  @override
  String get personaDailyTestHint => 'The test sends a single notice.';

  @override
  String personaDailyViewChat(String persona) {
    return 'View chat with $persona';
  }

  @override
  String get personaDailyOpenAndroidSettings => 'Open Android settings';

  @override
  String personaDailyStateUpdatedAnnouncement(String status) {
    return 'Delivery status updated: $status';
  }

  @override
  String get processingFailed => 'Processing failed';

  @override
  String get parsingYourRecord => 'Parsing your record...';

  @override
  String get unableToParseRecord => 'Unable to parse your record.';

  @override
  String get attachedImageFallbackAlt => 'Attached image';

  @override
  String get pauseAnimation => 'Pause animation';

  @override
  String get resumeAnimation => 'Resume animation';

  @override
  String get dismissBannerTooltip => 'Dismiss banner';

  @override
  String get removeImageTooltip => 'Remove image';

  @override
  String get searchLogsTooltip => 'Search logs';

  @override
  String get showApiKeyTooltip => 'Show API key';

  @override
  String get hideApiKeyTooltip => 'Hide API key';

  @override
  String get showSecretKeyTooltip => 'Show secret key';

  @override
  String get hideSecretKeyTooltip => 'Hide secret key';

  @override
  String get toggleDropdownTooltip => 'Show options';

  @override
  String get playAudioTooltip => 'Play audio';

  @override
  String get pauseAudioTooltip => 'Pause audio';

  @override
  String get clearSearchTooltip => 'Clear search';

  @override
  String get modelFallbackNoProviders => 'No provider configured';

  @override
  String get modelFallbackPrioritySheetTitle => 'Fallback priority';

  @override
  String get modelFallbackPrioritySheetSubtitle =>
      'Drag to set the order in which models are tried if a request fails.';

  @override
  String get modelFallbackToggleTitle => 'Automatic fallback';

  @override
  String get modelFallbackToggleSubtitle =>
      'If the current provider fails (rate limit, offline, error), try the others automatically.';

  @override
  String get modelFallbackPriorityOrderTitle => 'Fallback priority order';

  @override
  String get knowledgeDirectoryLoadFailed => 'Could not load this folder.';

  @override
  String get knowledgeFileLoadFailed => 'Could not load this file.';

  @override
  String get memoryLoadFailed => 'Could not load memory.';

  @override
  String get tagTreeLoadFailed => 'Could not load tags.';

  @override
  String get savedViewsLoadFailed => 'Could not load saved views.';

  @override
  String get topicsLoadFailed => 'Could not load topics.';

  @override
  String get glossaryLoadFailed => 'Could not load the glossary.';

  @override
  String get reportRevisionsLoadFailed => 'Could not load revision history.';

  @override
  String get locationSearchSemanticLabel => 'Search location';

  @override
  String get locationSearchLoading => 'Searching places...';

  @override
  String get locationSearchEmpty => 'No places found for this search.';

  @override
  String get locationSearchError =>
      'Could not search places. Check your connection and try again.';

  @override
  String get clearSearchAction => 'Clear';

  @override
  String get personaWeeklyMetricsTitle => 'Weekly Persona Metrics';

  @override
  String get personaWeeklyMetricsSubtitle =>
      '7-day local baseline for persona reach, relevance, and reminders';

  @override
  String get personaWeeklyMetricsCopyMarkdown => 'Copy Markdown';

  @override
  String get personaWeeklyMetricsShareMarkdown => 'Share';

  @override
  String get personaWeeklyMetricsCopiedSnackbar =>
      'Weekly metrics Markdown copied to clipboard.';

  @override
  String get personaWeeklyMetricsLoadError =>
      'Could not load weekly persona metrics.';

  @override
  String get personaWeeklyMetricsPrivacyNote =>
      '100% local baseline. Exports contain aggregated counts only — zero note contents or chat text.';

  @override
  String personaWeeklyMetricsPeriod(String start, String end, int days) {
    return 'Period: $start to $end ($days days)';
  }

  @override
  String get personaWeeklyMetricsStatusInsufficient => 'Insufficient data';

  @override
  String get personaWeeklyMetricsStatusEstablishing => 'Establishing baseline';

  @override
  String get personaWeeklyMetricsStatusEstablished => 'Baseline established';

  @override
  String get personaWeeklyMetricsBaselineNote =>
      'Collecting local baseline samples — no hardcoded targets yet.';

  @override
  String personaWeeklyMetricsSamplesSummary(int deliveries, int nudges,
      int greetings, int relevance, int reminders, int taps, int feedback) {
    return 'Samples: $deliveries deliveries ($nudges contextual, $greetings greetings) · $relevance relevance · $reminders reminders ($taps taps) · $feedback feedback';
  }

  @override
  String get personaWeeklyMetricsSectionDailyReach => '1. Daily Reach';

  @override
  String get personaWeeklyMetricsAndroidDeliveryDays => 'Android delivery days';

  @override
  String get personaWeeklyMetricsBackgroundDeliveryDays =>
      'Background/lock-screen delivery days';

  @override
  String get personaWeeklyMetricsDaysWithContextualNudge =>
      'Days with contextual nudge';

  @override
  String get personaWeeklyMetricsDaysWithDailyGreeting =>
      'Days with daily greeting';

  @override
  String get personaWeeklyMetricsSectionMeaningfulReturn =>
      '2. Meaningful Return Rate';

  @override
  String get personaWeeklyMetricsExcludesOpenOnly =>
      'Excludes notification open-only taps';

  @override
  String get personaWeeklyMetricsContextualNudge => 'Contextual nudge';

  @override
  String get personaWeeklyMetricsDailyGreeting => 'Daily greeting';

  @override
  String get personaWeeklyMetricsOverall => 'Overall';

  @override
  String personaWeeklyMetricsOpensSummary(int opens, String rate) {
    return 'opens: $opens ($rate)';
  }

  @override
  String get personaWeeklyMetricsSectionContextRelevance =>
      '3. Context Relevance';

  @override
  String personaWeeklyMetricsContextRelevanceBreakdown(
      int rightTarget, int clearWhyNow, int total) {
    return 'right target: $rightTarget/$total · clear why-now: $clearWhyNow/$total';
  }

  @override
  String get personaWeeklyMetricsNoRelevanceSamples =>
      'No relevance samples yet. Rate proactive persona messages in chat.';

  @override
  String get personaWeeklyMetricsSectionReminderReliability =>
      '4. Reminder Reliability';

  @override
  String get personaWeeklyMetricsOnTime => 'On-time delivery';

  @override
  String personaWeeklyMetricsReminderBreakdown(
      int late, int missed, int duplicate) {
    return 'Late: $late · Missed: $missed · Duplicate: $duplicate';
  }

  @override
  String get personaWeeklyMetricsCorrectTargetOpen =>
      'Correct target open rate';

  @override
  String get personaWeeklyMetricsSectionFeedbackAdaptation =>
      '5. Feedback Adaptation';

  @override
  String get personaWeeklyMetricsOverallHonored => 'Overall honored';

  @override
  String get personaWeeklyMetricsDirectiveSnooze => 'Snooze';

  @override
  String get personaWeeklyMetricsDirectiveDismissal => 'Dismissal';

  @override
  String get personaWeeklyMetricsDirectivePreferenceChange =>
      'Preference change';

  @override
  String get personaWeeklyMetricsNotAvailable => 'n/a';

  @override
  String get personaWeeklyMetricsRefreshError =>
      'Couldn\'t refresh metrics — showing last loaded report.';

  @override
  String get personaWeeklyMetricsCopyError =>
      'Couldn\'t copy Markdown summary.';

  @override
  String get personaWeeklyMetricsShareError =>
      'Couldn\'t share Markdown summary.';

  @override
  String get personaRelevanceRelevant => 'Relevant';

  @override
  String get personaRelevanceOffTarget => 'Off-target';

  @override
  String get personaRelevanceClearWhyNow => 'Clear why-now';

  @override
  String get personaRelevanceDismissTooltip => 'Dismiss feedback prompt';

  @override
  String get personaRelevanceSavedSnackbar =>
      'Relevance feedback saved locally.';

  @override
  String get personaRelevanceSaveErrorSnackbar =>
      'Couldn\'t save relevance feedback. Please try again.';

  @override
  String get horizonteTodayNextTask => 'Next task';

  @override
  String get horizonteTodayCaptureAction => 'Capture';

  @override
  String get horizonteTodayLastLightExplore => 'Explore daylight';

  @override
  String get horizonteActivityTitle => 'Current activity';

  @override
  String get horizonteActivityIdleTitle => 'All quiet right now';

  @override
  String get horizonteActivityIdleSubtitle =>
      'No activity running on this device.';

  @override
  String get horizonteActivityPausedTitle => 'Processing paused';

  @override
  String get horizonteActivityPausedSubtitle =>
      'Your content is saved on this device.';

  @override
  String get horizonteActivityResume => 'Resume';

  @override
  String get horizonteActivityStop => 'Stop activity';

  @override
  String get horizonteCaptureTitle => 'What do you want to save?';

  @override
  String get horizonteCaptureWriteNote => 'Write a note';

  @override
  String get horizonteCaptureRecordAudio => 'Record audio';

  @override
  String get horizonteCaptureCreateTask => 'Create task';

  @override
  String get horizonteCaptureDraftPreserved => 'Draft preserved';

  @override
  String get horizonteCaptureDraftSubtitle => 'Come back to continue';

  @override
  String get horizonteDrawerGroupLibrary => 'Library';

  @override
  String get horizonteDrawerGroupIntelligence => 'Intelligence';

  @override
  String get horizonteDrawerGroupAccount => 'Account';

  @override
  String get horizonteShortcutsListTitle => 'Quick access';

  @override
  String get horizonteShortcutsViewAsList => 'View as list';

  @override
  String get horizonteSetupHeadline => 'Start with your journal';

  @override
  String get horizonteSetupLocalHint =>
      'Use on this phone only · connect PC later';

  @override
  String get horizonteLanguageApply => 'Apply language';

  @override
  String get horizonteLanguagePreviewLabel => 'Preview';

  @override
  String get speechModelWifiWaiting =>
      'Waiting for Wi-Fi to avoid using mobile data. Turn off \"Download on Wi-Fi only\" to download now.';

  @override
  String get horizonteVoiceCaptureTitle => 'Record note';

  @override
  String get horizonteVoiceReviewHint =>
      'Review and edit the transcript before sending.';

  @override
  String get horizonteVoiceContinue => 'Continue to review';

  @override
  String get horizonteVoiceTryAgain => 'Record again';

  @override
  String get horizonteVoiceInterruptedInBackground =>
      'Recording stopped because the app went to the background. Record again when ready.';

  @override
  String get globalSearchCardOnlyFiltersHint =>
      'Media and tag filters show journal cards only.';

  @override
  String get horizonteActivityPause => 'Pause recording';

  @override
  String horizonteActivityActiveCount(int count) {
    return '$count active';
  }

  @override
  String horizonteActivityBatchProgress(int done, int total) {
    return '$done of $total completed';
  }

  @override
  String get journalingStatsTitle => 'Journaling Stats';

  @override
  String get journalingStatsRange7d => '7 days';

  @override
  String get journalingStatsRange30d => '30 days';

  @override
  String get journalingStatsRange90d => '90 days';

  @override
  String get journalingStatsCurrentStreak => 'Current streak';

  @override
  String get journalingStatsActiveDays => 'Active days';

  @override
  String get journalingStatsTotalEntries => 'Total entries';

  @override
  String get journalingStatsTotalWords => 'Total words';

  @override
  String journalingStatsDaysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get journalingStatsFirstDayNote =>
      'A calm start — your first day in this window is recorded.';

  @override
  String get journalingStatsEmptyMessage =>
      'No journal entries in this period yet. When you write, your pace and habits will appear here quietly.';

  @override
  String get journalingStatsLoadError =>
      'Could not load your journaling stats right now.';

  @override
  String get journalingStatsRefreshError =>
      'Could not refresh your journaling stats. Showing previously loaded data.';

  @override
  String get journalingStatsActivitySection => 'Activity';

  @override
  String get journalingStatsActivityDailySubtitle => 'Entries per day';

  @override
  String get journalingStatsActivityWeeklySubtitle => 'Entries per week';

  @override
  String journalingStatsActivityChartDailySemantics(String startDate,
      String endDate, int activeCount, int totalCount, int peakCount) {
    String _temp0 = intl.Intl.pluralLogic(
      peakCount,
      locale: localeName,
      other: 'entries',
      one: 'entry',
    );
    return 'Activity chart from $startDate to $endDate. $activeCount of $totalCount active days, peak of $peakCount $_temp0 in a day.';
  }

  @override
  String journalingStatsActivityChartWeeklySemantics(String startDate,
      String endDate, int activeCount, int totalCount, int peakCount) {
    String _temp0 = intl.Intl.pluralLogic(
      peakCount,
      locale: localeName,
      other: 'entries',
      one: 'entry',
    );
    return 'Activity chart from $startDate to $endDate. $activeCount of $totalCount active weeks, peak of $peakCount $_temp0 in a week.';
  }

  @override
  String get journalingStatsSourcesSection => 'Entry formats';

  @override
  String get journalingStatsSourceText => 'Text';

  @override
  String get journalingStatsSourceImages => 'Photos';

  @override
  String get journalingStatsSourceAudio => 'Audio';

  @override
  String get journalingStatsTopTagsSection => 'Top tags';

  @override
  String get journalingStatsNoTags =>
      'Tags you add to entries will appear here.';

  @override
  String calendarStatsStreakLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-day streak',
      one: '1-day streak',
    );
    return '$_temp0';
  }

  @override
  String calendarStatsActiveMonthLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active days this month',
      one: '1 active day this month',
    );
    return '$_temp0';
  }

  @override
  String get calendarStatsEmptySummary =>
      'Start a quiet streak — view journaling stats';

  @override
  String get calendarStatsOpenTooltip => 'Open Journaling Stats';

  @override
  String get calendarStatsLoading => 'Loading journaling stats...';

  @override
  String get calendarStatsLoadError => 'Couldn\'t load journaling stats';

  @override
  String get calendarMonthLoadError => 'Couldn\'t load entries for this month.';

  @override
  String get journalMapTitle => 'Map';

  @override
  String get journalMapEmptyTitle => 'No geotagged memories yet';

  @override
  String get journalMapEmptyDescription =>
      'Open any entry and add a location to see your memories pinned on the map.';

  @override
  String get journalMapLoadError => 'Could not load map locations right now.';

  @override
  String journalMapEntriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$_temp0';
  }

  @override
  String journalMapPlacesSummary(int entryCount, int placeCount) {
    String _temp0 = intl.Intl.pluralLogic(
      entryCount,
      locale: localeName,
      other: '$entryCount memories',
      one: '1 memory',
    );
    String _temp1 = intl.Intl.pluralLogic(
      placeCount,
      locale: localeName,
      other: '$placeCount places',
      one: '1 place',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get journalMapFitAllTooltip => 'Show all pins';

  @override
  String get journalMapRefreshTooltip => 'Refresh map';

  @override
  String get journalMapOfflineTilesNotice =>
      'Map tiles unavailable offline. Your pins still work.';

  @override
  String get journalMapUnknownPlace => 'Pinned location';

  @override
  String get journalMapUntitledEntry => 'Untitled entry';

  @override
  String journalMapPinSemanticLabel(String place, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
    );
    return '$place, $_temp0';
  }

  @override
  String get journalReminderTitle => 'Daily journaling reminder';

  @override
  String get journalReminderDescription =>
      'Schedule a local notification to open a new journal entry';

  @override
  String get journalReminderEnableLabel => 'Daily reminder';

  @override
  String get journalReminderEnableSubtitle =>
      'Send a local reminder on selected days';

  @override
  String get journalReminderTimeLabel => 'Reminder time';

  @override
  String get journalReminderDaysLabel => 'Repeat on';

  @override
  String get journalReminderCustomPromptLabel => 'Custom prompt (optional)';

  @override
  String get journalReminderCustomPromptHint => 'e.g. What stood out today?';

  @override
  String get journalReminderChannelName => 'Daily journaling reminders';

  @override
  String get journalReminderChannelDescription =>
      'Scheduled local reminders to write a journal entry';

  @override
  String get journalReminderDefaultNotificationTitle => 'Time to journal';

  @override
  String get journalReminderDefaultNotificationBody =>
      'Take a minute to capture a thought or memory.';

  @override
  String get journalReminderPermissionBlockedTitle =>
      'Notifications are disabled';

  @override
  String get journalReminderPermissionBlockedBody =>
      'Allow notifications so your daily journaling reminder can be delivered.';

  @override
  String get journalReminderRequestPermission => 'Allow notifications';

  @override
  String get journalReminderOpenSystemSettings => 'System settings';

  @override
  String get journalReminderWeekdayMon => 'Mon';

  @override
  String get journalReminderWeekdayTue => 'Tue';

  @override
  String get journalReminderWeekdayWed => 'Wed';

  @override
  String get journalReminderWeekdayThu => 'Thu';

  @override
  String get journalReminderWeekdayFri => 'Fri';

  @override
  String get journalReminderWeekdaySat => 'Sat';

  @override
  String get journalReminderWeekdaySun => 'Sun';

  @override
  String get journalReminderScheduleSaved => 'Daily reminder updated.';

  @override
  String get journalReminderScheduleError =>
      'Could not update the reminder schedule.';

  @override
  String get journalReminderLoadError => 'Could not load reminder settings.';

  @override
  String get journalReminderMinOneDaySelected =>
      'Select at least one day, or turn off the daily reminder above.';

  @override
  String get loadingStoredBackups => 'Loading stored backups...';

  @override
  String get storedBackupsLoadError => 'Could not load stored backups.';

  @override
  String get estimatedSizeLoadError => 'Could not calculate backup size.';

  @override
  String get backupLocationLoadError => 'Could not read backup location.';

  @override
  String get writingTemplatesTitle => 'Writing templates';

  @override
  String get writingTemplatesDescription =>
      'Create and manage reusable note templates for quick capture.';

  @override
  String get writingTemplatesManage => 'Manage';

  @override
  String get writingTemplatesNew => 'New template';

  @override
  String get writingTemplatesEdit => 'Edit template';

  @override
  String get writingTemplatesDelete => 'Delete template';

  @override
  String get writingTemplatesBuiltInSection => 'Built-in templates';

  @override
  String get writingTemplatesCustomSection => 'Your templates';

  @override
  String get writingTemplatesBuiltInBadge => 'Built-in';

  @override
  String get writingTemplatesEmptyCustom =>
      'No custom templates yet. Create one to reuse your own prompts.';

  @override
  String get writingTemplateTitleLabel => 'Template name';

  @override
  String get writingTemplateTitleHint => 'e.g. 1:1 Notes or End-of-Day Review';

  @override
  String get writingTemplateBodyLabel => 'Template content (Markdown)';

  @override
  String get writingTemplateBodyHint =>
      '## Highlights\n- \n\n## Next steps\n- ';

  @override
  String get writingTemplateValidationEmpty =>
      'Enter both a template name and content.';

  @override
  String get writingTemplateDeleteConfirmTitle => 'Delete template?';

  @override
  String get writingTemplateDeleteConfirmMessage =>
      'This custom template will be permanently removed.';

  @override
  String get writingTemplateDiscardConfirmTitle => 'Discard changes?';

  @override
  String get writingTemplateDiscardConfirmMessage =>
      'You have unsaved edits to this template. Discard them?';

  @override
  String get writingTemplateApplyTitle => 'Apply template?';

  @override
  String get writingTemplateApplyMessage =>
      'You already have text in this note. Append the template below your draft or replace it?';

  @override
  String get writingTemplateAppend => 'Append';

  @override
  String get writingTemplateReplace => 'Replace';

  @override
  String get writingTemplateMorningCheckInTitle => 'Morning Check-In';

  @override
  String get writingTemplateDailyGratitudeTitle => 'Daily Gratitude';

  @override
  String get writingTemplateWeeklyReviewTitle => 'Weekly Review';

  @override
  String get writingTemplateMeetingNotesTitle => 'Meeting Notes';

  @override
  String get lumenNotesTitle => 'Lumen notes';

  @override
  String get lumenNoteTitle => 'Lumen note';

  @override
  String get lumenNotesLoadFailed => 'Could not load notes.';

  @override
  String get lumenNotesEmpty => 'No Lumen notes synced yet.';

  @override
  String get lumenNoteUntitled => 'Untitled';

  @override
  String get lumenNoteSummarySection => 'Summary';

  @override
  String get lumenNoteKeyPointsSection => 'Key points';

  @override
  String get lumenNoteActionsSection => 'Actions (read-only)';

  @override
  String get lumenNoteTranscriptSection => 'Transcript';

  @override
  String get lumenNoteCommentsSection => 'Comments';

  @override
  String get lumenNoteNoComments => 'No comments yet.';

  @override
  String lumenNoteReplyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String get lumenNoteCancelReply => 'Cancel reply';

  @override
  String get lumenNoteReplyHint => 'Write a reply...';

  @override
  String get lumenNoteSendReply => 'Send reply';

  @override
  String get lumenNoteAuthorYou => 'You';

  @override
  String get lumenNoteAuthorPersona => 'Persona';

  @override
  String get lumenNoteReplyAction => 'Reply';

  @override
  String get lumenNoteReplyFailed => 'Could not send the reply. Try again.';

  @override
  String get lumenNoteDeleteFailed =>
      'Could not delete the comment. Try again.';

  @override
  String get lumenNotesLoading => 'Loading Lumen notes';

  @override
  String get lumenNotesSyncFailed =>
      'Could not sync with Lumen. Showing the notes saved on this phone.';

  @override
  String get lumenNoteTodoDone => 'Done';

  @override
  String get lumenNoteTodoOpen => 'Pending';

  @override
  String get lumenNoteDeleteConfirmTitle => 'Delete comment?';

  @override
  String get lumenNoteDeleteConfirmBody =>
      'This comment will be removed from the note.';

  @override
  String get lumenNoteDeleteAction => 'Delete';

  @override
  String get lumenNoteDeleteComment => 'Delete comment';

  @override
  String get lumenNotesSearchHint => 'Search Lumen notes...';

  @override
  String get lumenNotesSearchClear => 'Clear search';

  @override
  String get lumenNotesFilterAll => 'All';

  @override
  String get lumenNotesSearchEmpty => 'No Lumen notes match your search.';

  @override
  String get lumenNotesClearFilters => 'Clear filters';

  @override
  String get lumenNoteCopyMarkdown => 'Copy note';

  @override
  String get lumenNoteCopied => 'Note copied to clipboard.';

  @override
  String get lumenNoteCopyFailed => 'Could not copy the note.';

  @override
  String get lumenNoteShareMarkdown => 'Share note';

  @override
  String get lumenNoteShareFailed => 'Could not share the note.';

  @override
  String get lumenNoteCommentsLoading => 'Loading comments...';

  @override
  String get lumenNoteCommentsLoadFailed => 'Could not load comments.';

  @override
  String get lumenNoteDiscardReplyTitle => 'Discard reply?';

  @override
  String get lumenNoteDiscardReplyBody => 'Your unsaved reply will be lost.';

  @override
  String get lumenNoteDiscardReplyAction => 'Discard';

  @override
  String get lumenNoteKeepEditing => 'Keep editing';

  @override
  String get todoShortcutsLumenUniqueTimesWarning =>
      'Shortcuts only sync with Lumen with 3 different times';

  @override
  String chatReplyingTo(String name) {
    return 'Replying to $name';
  }

  @override
  String chatReplyingToSemantics(String speaker, String target) {
    return '$speaker replying to $target';
  }

  @override
  String get discussionInProgress => 'Personas are replying…';

  @override
  String get discussionStop => 'Stop';

  @override
  String get discussionStopSemantics => 'Stop persona discussion';

  @override
  String get discussionHearAnotherView => 'Hear another point of view';

  @override
  String get personaDiscussionSettingTitle => 'Persona discussion';

  @override
  String get personaDiscussionTokensNote => 'Extra turns use more tokens.';

  @override
  String get personaDiscussionOptionSingle => 'One call per message';

  @override
  String personaDiscussionOptionExtra(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'extra turns',
      one: 'extra turn',
    );
    return 'Up to $count $_temp0';
  }

  @override
  String get personaVoicePilotTitle => 'Persona voices pilot';

  @override
  String get personaVoicePilotDescription =>
      'Applies the direct tone to the 5 pilot personas. You can revert this at any time.';

  @override
  String get conversationsTitle => 'Conversations';

  @override
  String get conversationsSearch => 'Search conversations';

  @override
  String get conversationsNoMatch => 'No conversation matches this search.';

  @override
  String get conversationsNew => 'New conversation';

  @override
  String get conversationsReadOnly => 'read-only';

  @override
  String get conversationDeleted => 'Conversation deleted';

  @override
  String get moreActions => 'More actions';

  @override
  String get undoAction => 'Undo';

  @override
  String get conversationsLoadFailed =>
      'Your conversations couldn\'t be opened now.';

  @override
  String get chatEmptyTitle => 'What do you want to think about?';

  @override
  String get chatEmptyBody => 'I can read your journal, tasks and memory.';

  @override
  String get chatStarterOverdue =>
      'Which overdue tasks should I sort out first?';

  @override
  String get chatStarterPlanToday => 'Help me plan today with my open tasks';

  @override
  String get chatStarterToday => 'What stands out in what I recorded today?';

  @override
  String get chatStarterWeek => 'What did my records show this week?';

  @override
  String get technicalDetails => 'Technical details';

  @override
  String get chatInputHint => 'Ask or tell me something';

  @override
  String get insightsTitle => 'Insights';

  @override
  String insightBasedOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records',
      one: '1 record',
    );
    return 'Based on $_temp0';
  }

  @override
  String get insightWhereFrom => 'Where it came from';

  @override
  String get insightUnpin => 'Unpin';

  @override
  String get insightPin => 'Pin';

  @override
  String get insightNotHelpful => 'Not helpful';

  @override
  String get insightDiscuss => 'Talk about this';

  @override
  String get insightUntitledRecord => 'Untitled record';

  @override
  String get horizonteDrawerGroupGoTo => 'Go to';

  @override
  String get personasMenu => 'Personas';

  @override
  String get personaJoinsConversations => 'Joins conversations';

  @override
  String get personaEdit => 'Edit persona';

  @override
  String get personaDelete => 'Delete persona';

  @override
  String get personaChoose => 'Choose a persona';

  @override
  String get personasEmptyBody =>
      'Personas read your records from different angles and talk with you.';

  @override
  String get calendarKindRecord => 'Record';

  @override
  String get calendarKindTask => 'Task';

  @override
  String get calendarKindTaskDone => 'Done';

  @override
  String calendarDayRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count records',
      one: '1 record',
    );
    return '$_temp0';
  }

  @override
  String calendarDayOpenTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open tasks',
      one: '1 open task',
    );
    return '$_temp0';
  }

  @override
  String get calendarLegend =>
      'The sun grows with the records of the day; a dot marks an open task.';

  @override
  String calendarNothingOnDate(Object date) {
    return 'Nothing on $date';
  }

  @override
  String get calendarTasksLoadError => 'Couldn\'t load your tasks.';

  @override
  String get agendaTitle => 'Calendar';

  @override
  String get settingsGroupModel => 'Artificial intelligence';

  @override
  String get settingsGroupPersonas => 'Personas and comments';

  @override
  String get settingsGroupJournal => 'Journal';

  @override
  String get settingsGroupTasks => 'Tasks and assistant';

  @override
  String get settingsGroupVoice => 'Voice and transcription';

  @override
  String get settingsGroupPrivacy => 'Search, privacy and permissions';

  @override
  String get settingsGroupData => 'Data and backup';

  @override
  String get settingsGroupLumen => 'Lumen on the computer';

  @override
  String get settingsGroupGeneral => 'Language and app';

  @override
  String get settingsGroupAdvanced => 'Advanced';

  @override
  String get settingsAdvancedSummary => 'Lab, diagnostics and usage';

  @override
  String get settingsStateNoModel => 'No model configured';

  @override
  String settingsStatePersonas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas join conversations',
      one: '1 persona joins conversations',
      zero: 'No persona joins conversations',
    );
    return '$_temp0';
  }

  @override
  String settingsStateReminderOn(Object time) {
    return 'Reminder at $time';
  }

  @override
  String get settingsStateReminderOff => 'Reminder off';

  @override
  String get settingsStateTranscriptionLocal => 'Transcribes on this device';

  @override
  String get settingsStateTranscriptionCloud =>
      'Transcribes with the configured service';

  @override
  String get settingsStateSearchMeaning => 'Search by meaning on';

  @override
  String get settingsStateSearchWords => 'Search by words';

  @override
  String get settingsStatePermissionMissing => 'A permission is missing';

  @override
  String settingsStateBackupLast(Object date) {
    return 'Last automatic backup on $date';
  }

  @override
  String get settingsStateBackupPending => 'Automatic backup on, none done yet';

  @override
  String get settingsStateBackupOff => 'Automatic backup off';

  @override
  String get settingsStateLumenPaired => 'Paired';

  @override
  String get settingsStateLumenNotPaired => 'Not paired';

  @override
  String get settingsChangePhoto => 'Change photo';

  @override
  String get settingsDebugSummary => 'Logs, tasks, agents and model usage';

  @override
  String get systemAuthorizationSubtitle =>
      'Notifications, microphone, photos and health';

  @override
  String get memoryRecentSection => 'Learned recently';

  @override
  String memoryOriginRecord(Object date) {
    return 'From the entry of $date';
  }

  @override
  String get memoryOriginRecordNoDate => 'From an entry';

  @override
  String memoryOriginConversation(Object date) {
    return 'From a conversation on $date';
  }

  @override
  String memoryOriginLearned(Object date) {
    return 'Learned on $date';
  }

  @override
  String get memoryOriginProfile => 'Summary of several entries';

  @override
  String get memoryDeclared => 'Corrected by you';

  @override
  String get memorySeeSource => 'See source';

  @override
  String get memoryCorrect => 'Correct';

  @override
  String get memoryForget => 'Forget';

  @override
  String get memoryForgotten => 'Memory forgotten';

  @override
  String get memoryChangeFailed => 'Could not change the memory. Try again.';

  @override
  String get memoryUpdateTitle => 'Your profile was rewritten';

  @override
  String memoryUpdateSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines changed. See and choose.',
      one: '1 line changed. See and choose.',
    );
    return '$_temp0';
  }

  @override
  String get memoryUpdateBefore => 'Before';

  @override
  String get memoryUpdateAfter => 'Now';

  @override
  String get memoryUpdateBecause => 'Because you recorded';

  @override
  String get memoryUpdateKeepNew => 'Keep the new one';

  @override
  String get memoryUpdateKeepOld => 'Go back to the previous one';

  @override
  String get memoryEmptyBody =>
      'Nothing remembered yet. What lasts from your entries will appear here.';

  @override
  String knowledgeChangedOn(Object date) {
    return 'Changed on $date';
  }

  @override
  String get knowledgeSeeRecord => 'See the latest entry behind it';

  @override
  String get knowledgeFolders => 'Folders';

  @override
  String todayTasksSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks left today.',
      one: '1 task left today.',
      zero: 'Nothing due today.',
    );
    return '$_temp0';
  }

  @override
  String todayEntriesSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries kept.',
      one: '1 entry kept.',
      zero: 'No entry yet.',
    );
    return '$_temp0';
  }

  @override
  String todayOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count overdue',
      one: '1 overdue',
    );
    return '$_temp0';
  }

  @override
  String todayAfterTime(Object time) {
    return 'Next, after $time';
  }

  @override
  String get todayNothingAfter => 'Nothing scheduled';

  @override
  String get todayRestIsYours => 'The rest of the day is yours.';

  @override
  String get todayBackToNow => 'Back to now';

  @override
  String get todayHappened => 'What happened';

  @override
  String get todayTalk => 'Talk to Segunda Mente';

  @override
  String get todayTalkHint => 'Ask about your day or your entries';

  @override
  String get focusStart => 'Focus on this task';

  @override
  String get focusTitle => 'Focus';

  @override
  String get focusPause => 'Pause';

  @override
  String get focusResume => 'Resume';

  @override
  String get focusExit => 'Leave focus';

  @override
  String get focusDone => 'Complete task';

  @override
  String get focusOver => 'Time is up. Complete it or keep going.';

  @override
  String get focusMore => '5 more minutes';

  @override
  String focusRemaining(Object time) {
    return '$time remaining';
  }

  @override
  String focusPresetMinutes(int minutes) {
    return '${minutes}m';
  }

  @override
  String focusPresetTooltip(int minutes) {
    return 'Set focus duration to $minutes minutes';
  }

  @override
  String get focusSubtractFive => '-5 min';

  @override
  String get focusAddFive => '+5 min';

  @override
  String get focusSubtractFiveTooltip => 'Subtract 5 minutes';

  @override
  String get focusAddFiveTooltip => 'Add 5 minutes';

  @override
  String get inboxFilterAll => 'All';

  @override
  String get inboxEmptyAll => 'Nothing waiting for you.';

  @override
  String inboxWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items waiting for you.',
      one: '1 item waiting for you.',
      zero: 'Nothing waiting for you.',
    );
    return '$_temp0';
  }

  @override
  String get inboxOriginQuestion => 'A question from the AI';

  @override
  String get inboxOriginProposal => 'The AI suggests, you decide';

  @override
  String get inboxOriginComment => 'News in one of your entries';

  @override
  String inboxOverdueTask(Object date) {
    return 'Overdue task · $date';
  }

  @override
  String get inboxPhotoOrAction => 'Sent something new';

  @override
  String get captureTalk => 'Talk to Segunda Mente';

  @override
  String get entryEditTime => 'Change date and time';

  @override
  String get entryEditPlace => 'Change place';

  @override
  String get entryConversation => 'Conversation';

  @override
  String get entryPhoto => 'Photo from the entry';
}
