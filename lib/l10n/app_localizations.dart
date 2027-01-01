import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pt')
  ];

  /// No description provided for @preparingSelectedPhotos.
  ///
  /// In en, this message translates to:
  /// **'Preparing photos…'**
  String get preparingSelectedPhotos;

  /// No description provided for @selectedPhotosPreparationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare photos. Retry or remove the marked photos.'**
  String get selectedPhotosPreparationFailed;

  /// No description provided for @timesLabel.
  ///
  /// In en, this message translates to:
  /// **'Times'**
  String get timesLabel;

  /// No description provided for @modelSetAsDefault.
  ///
  /// In en, this message translates to:
  /// **'Set {modelId} as default model'**
  String modelSetAsDefault(Object modelId);

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @unknownModel.
  ///
  /// In en, this message translates to:
  /// **'Unknown model'**
  String get unknownModel;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @confirmClear.
  ///
  /// In en, this message translates to:
  /// **'Confirm clear'**
  String get confirmClear;

  /// No description provided for @confirmClearTokenMessage.
  ///
  /// In en, this message translates to:
  /// **'Clear current user? You will need to enter user ID again.'**
  String get confirmClearTokenMessage;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @tokenCleared.
  ///
  /// In en, this message translates to:
  /// **'User cleared'**
  String get tokenCleared;

  /// No description provided for @selectDateRangeOptional.
  ///
  /// In en, this message translates to:
  /// **'Select date range (optional):'**
  String get selectDateRangeOptional;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get endDate;

  /// No description provided for @select.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get select;

  /// No description provided for @processLimitOptional.
  ///
  /// In en, this message translates to:
  /// **'Process limit (optional)'**
  String get processLimitOptional;

  /// No description provided for @leaveEmptyForAll.
  ///
  /// In en, this message translates to:
  /// **'Leave empty to process all'**
  String get leaveEmptyForAll;

  /// No description provided for @startProcessing.
  ///
  /// In en, this message translates to:
  /// **'Start processing'**
  String get startProcessing;

  /// No description provided for @userIdNotFound.
  ///
  /// In en, this message translates to:
  /// **'User ID not found'**
  String get userIdNotFound;

  /// No description provided for @createTaskFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to create task: {error}'**
  String createTaskFailed(Object error);

  /// No description provided for @reprocessCards.
  ///
  /// In en, this message translates to:
  /// **'Reprocess cards'**
  String get reprocessCards;

  /// No description provided for @reprocessCardsTaskCreated.
  ///
  /// In en, this message translates to:
  /// **'Reprocess request queued in Super Agent'**
  String get reprocessCardsTaskCreated;

  /// No description provided for @reprocessCardsDownstreamMode.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get reprocessCardsDownstreamMode;

  /// No description provided for @reprocessCardsCardOnly.
  ///
  /// In en, this message translates to:
  /// **'Cards only'**
  String get reprocessCardsCardOnly;

  /// No description provided for @reprocessCardsCardOnlyDesc.
  ///
  /// In en, this message translates to:
  /// **'Ask Super Agent to review and regenerate the selected timeline cards.'**
  String get reprocessCardsCardOnlyDesc;

  /// No description provided for @reprocessCardsRerunDownstream.
  ///
  /// In en, this message translates to:
  /// **'Cards and related follow-ups'**
  String get reprocessCardsRerunDownstream;

  /// No description provided for @reprocessCardsRerunDownstreamDesc.
  ///
  /// In en, this message translates to:
  /// **'Ask Super Agent to also consider related PKM and insight updates when needed.'**
  String get reprocessCardsRerunDownstreamDesc;

  /// No description provided for @reanalyzeMediaAssets.
  ///
  /// In en, this message translates to:
  /// **'Re-read media attachments'**
  String get reanalyzeMediaAssets;

  /// No description provided for @reanalyzeMediaAssetsDesc.
  ///
  /// In en, this message translates to:
  /// **'Ask Super Agent to inspect attached media again when regenerating cards.'**
  String get reanalyzeMediaAssetsDesc;

  /// No description provided for @regenerateComments.
  ///
  /// In en, this message translates to:
  /// **'Regenerate comments'**
  String get regenerateComments;

  /// No description provided for @regenerateCommentsTaskCreated.
  ///
  /// In en, this message translates to:
  /// **'Regenerate comments task created, running in background'**
  String get regenerateCommentsTaskCreated;

  /// No description provided for @rebuildSearchIndex.
  ///
  /// In en, this message translates to:
  /// **'Rebuild search index'**
  String get rebuildSearchIndex;

  /// No description provided for @rebuildSearchIndexSuccess.
  ///
  /// In en, this message translates to:
  /// **'Search index rebuilt successfully'**
  String get rebuildSearchIndexSuccess;

  /// No description provided for @rebuildSearchIndexFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to rebuild search index'**
  String get rebuildSearchIndexFailed;

  /// No description provided for @clearData.
  ///
  /// In en, this message translates to:
  /// **'Clear data'**
  String get clearData;

  /// No description provided for @confirmClearDataMessage.
  ///
  /// In en, this message translates to:
  /// **'Clear data?'**
  String get confirmClearDataMessage;

  /// No description provided for @confirmClearDataDeletesWorkspaceMessage.
  ///
  /// In en, this message translates to:
  /// **'All local workspace data for the current user will be deleted, including cards, media, knowledge files, insights, memory, chat history, and system state.\n\nThis action cannot be undone!'**
  String get confirmClearDataDeletesWorkspaceMessage;

  /// No description provided for @clearFailedAgentContexts.
  ///
  /// In en, this message translates to:
  /// **'Clear failed conversation context'**
  String get clearFailedAgentContexts;

  /// No description provided for @confirmClearFailedAgentContextsMessage.
  ///
  /// In en, this message translates to:
  /// **'Clear the saved conversation context for Insight and Schedule agents? This is useful after changing models when previous agent messages are no longer compatible. Facts, cards, knowledge, memories, and model settings will not be deleted.'**
  String get confirmClearFailedAgentContextsMessage;

  /// No description provided for @failedAgentContextsCleared.
  ///
  /// In en, this message translates to:
  /// **'Cleared {count} saved conversation context(s)'**
  String failedAgentContextsCleared(Object count);

  /// No description provided for @clearFailedAgentContextsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear conversation context: {error}'**
  String clearFailedAgentContextsFailed(Object error);

  /// No description provided for @cloneToTestUser.
  ///
  /// In en, this message translates to:
  /// **'Clone to test user'**
  String get cloneToTestUser;

  /// No description provided for @confirmCloneToTestUserMessage.
  ///
  /// In en, this message translates to:
  /// **'Copy the current workspace into a new local test user and switch to it. Agent runtime state is not copied. Your current user data will not be modified.'**
  String get confirmCloneToTestUserMessage;

  /// No description provided for @testUserIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Test user ID'**
  String get testUserIdLabel;

  /// No description provided for @testUserIdHelper.
  ///
  /// In en, this message translates to:
  /// **'Use letters, numbers, hyphen, or underscore.'**
  String get testUserIdHelper;

  /// No description provided for @testUserIdInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use only letters, numbers, hyphen, or underscore.'**
  String get testUserIdInvalid;

  /// No description provided for @overwriteExistingTestUser.
  ///
  /// In en, this message translates to:
  /// **'Replace existing test user with the same ID'**
  String get overwriteExistingTestUser;

  /// No description provided for @testUserCloneSuccess.
  ///
  /// In en, this message translates to:
  /// **'Switched to test user {userId}'**
  String testUserCloneSuccess(Object userId);

  /// No description provided for @testUserCloneFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to clone test user: {error}'**
  String testUserCloneFailed(Object error);

  /// No description provided for @dataClearedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Data cleared successfully'**
  String get dataClearedSuccess;

  /// No description provided for @clearDataFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear data: {error}'**
  String clearDataFailed(Object error);

  /// No description provided for @personalCenter.
  ///
  /// In en, this message translates to:
  /// **'Personal center'**
  String get personalCenter;

  /// No description provided for @viewLogs.
  ///
  /// In en, this message translates to:
  /// **'View logs'**
  String get viewLogs;

  /// No description provided for @systemAuthorization.
  ///
  /// In en, this message translates to:
  /// **'System authorization'**
  String get systemAuthorization;

  /// No description provided for @aiCharacterConfig.
  ///
  /// In en, this message translates to:
  /// **'AI character config'**
  String get aiCharacterConfig;

  /// No description provided for @modelConfig.
  ///
  /// In en, this message translates to:
  /// **'Model config'**
  String get modelConfig;

  /// No description provided for @agentConfig.
  ///
  /// In en, this message translates to:
  /// **'Agent config'**
  String get agentConfig;

  /// No description provided for @experimentalLab.
  ///
  /// In en, this message translates to:
  /// **'Labs'**
  String get experimentalLab;

  /// No description provided for @experimentalLabDescription.
  ///
  /// In en, this message translates to:
  /// **'Experimental features that may change or move later.'**
  String get experimentalLabDescription;

  /// No description provided for @modelUsageStats.
  ///
  /// In en, this message translates to:
  /// **'Model usage stats'**
  String get modelUsageStats;

  /// No description provided for @asyncTaskList.
  ///
  /// In en, this message translates to:
  /// **'Async task list'**
  String get asyncTaskList;

  /// No description provided for @clearLocalToken.
  ///
  /// In en, this message translates to:
  /// **'Clear user'**
  String get clearLocalToken;

  /// No description provided for @insightCardTemplates.
  ///
  /// In en, this message translates to:
  /// **'Insight card templates'**
  String get insightCardTemplates;

  /// No description provided for @timelineCardTemplates.
  ///
  /// In en, this message translates to:
  /// **'Timeline card templates'**
  String get timelineCardTemplates;

  /// No description provided for @logViewer.
  ///
  /// In en, this message translates to:
  /// **'Log viewer'**
  String get logViewer;

  /// No description provided for @autoRefresh.
  ///
  /// In en, this message translates to:
  /// **'Auto refresh'**
  String get autoRefresh;

  /// No description provided for @lineCount.
  ///
  /// In en, this message translates to:
  /// **'Line count: '**
  String get lineCount;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @loadStatsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load stats: {error}'**
  String loadStatsFailed(Object error);

  /// No description provided for @overview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get overview;

  /// No description provided for @daily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get daily;

  /// No description provided for @modelStatsByAgent.
  ///
  /// In en, this message translates to:
  /// **'By agent'**
  String get modelStatsByAgent;

  /// No description provided for @detail.
  ///
  /// In en, this message translates to:
  /// **'Detail'**
  String get detail;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @agent.
  ///
  /// In en, this message translates to:
  /// **'Agent'**
  String get agent;

  /// No description provided for @noData.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get noData;

  /// No description provided for @totalCalls.
  ///
  /// In en, this message translates to:
  /// **'Total calls'**
  String get totalCalls;

  /// No description provided for @calls.
  ///
  /// In en, this message translates to:
  /// **'Calls'**
  String get calls;

  /// No description provided for @callsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} calls'**
  String callsCount(Object count);

  /// No description provided for @selectDateRange.
  ///
  /// In en, this message translates to:
  /// **'Select date range'**
  String get selectDateRange;

  /// No description provided for @totalTokens.
  ///
  /// In en, this message translates to:
  /// **'Total tokens'**
  String get totalTokens;

  /// No description provided for @cacheRate.
  ///
  /// In en, this message translates to:
  /// **'Cache rate'**
  String get cacheRate;

  /// No description provided for @promptTokens.
  ///
  /// In en, this message translates to:
  /// **'Prompt tokens'**
  String get promptTokens;

  /// No description provided for @completionTokens.
  ///
  /// In en, this message translates to:
  /// **'Completion tokens'**
  String get completionTokens;

  /// No description provided for @cachedTokens.
  ///
  /// In en, this message translates to:
  /// **'Cached tokens'**
  String get cachedTokens;

  /// No description provided for @thoughtTokens.
  ///
  /// In en, this message translates to:
  /// **'Thought tokens'**
  String get thoughtTokens;

  /// No description provided for @prompt.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get prompt;

  /// No description provided for @completion.
  ///
  /// In en, this message translates to:
  /// **'Completion'**
  String get completion;

  /// No description provided for @cached.
  ///
  /// In en, this message translates to:
  /// **'Cached'**
  String get cached;

  /// No description provided for @thought.
  ///
  /// In en, this message translates to:
  /// **'Thought'**
  String get thought;

  /// No description provided for @model.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// No description provided for @scene.
  ///
  /// In en, this message translates to:
  /// **'Scene'**
  String get scene;

  /// No description provided for @sceneId.
  ///
  /// In en, this message translates to:
  /// **'Scene ID'**
  String get sceneId;

  /// No description provided for @tokenUsage.
  ///
  /// In en, this message translates to:
  /// **'Token usage'**
  String get tokenUsage;

  /// No description provided for @handler.
  ///
  /// In en, this message translates to:
  /// **'Handler'**
  String get handler;

  /// No description provided for @modelBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Model breakdown'**
  String get modelBreakdown;

  /// No description provided for @callDetails.
  ///
  /// In en, this message translates to:
  /// **'Call details'**
  String get callDetails;

  /// No description provided for @recordDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Record details: {scene}'**
  String recordDetailsTitle(Object scene);

  /// No description provided for @saveLlmConfigFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save LLM config: {error}'**
  String saveLlmConfigFailed(Object error);

  /// No description provided for @webHtmlPreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'HTML preview is not available on web. Please view on mobile.'**
  String get webHtmlPreviewUnavailable;

  /// No description provided for @saveUserInfoFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save user info: {error}'**
  String saveUserInfoFailed(Object error);

  /// No description provided for @totalEstimatedCost.
  ///
  /// In en, this message translates to:
  /// **'Total estimated cost'**
  String get totalEstimatedCost;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @totalTokenConsumption.
  ///
  /// In en, this message translates to:
  /// **'Total token consumption'**
  String get totalTokenConsumption;

  /// No description provided for @dataLoadFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Data load failed, please retry later.'**
  String get dataLoadFailedRetry;

  /// No description provided for @timelineLoadFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Timeline load failed, please retry later.'**
  String get timelineLoadFailedRetry;

  /// No description provided for @newPerspective.
  ///
  /// In en, this message translates to:
  /// **'New perspective'**
  String get newPerspective;

  /// No description provided for @startPoint.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startPoint;

  /// No description provided for @endPoint.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get endPoint;

  /// No description provided for @originalInput.
  ///
  /// In en, this message translates to:
  /// **'Original input'**
  String get originalInput;

  /// No description provided for @referenceContent.
  ///
  /// In en, this message translates to:
  /// **'Reference content'**
  String get referenceContent;

  /// No description provided for @referenceWithTitle.
  ///
  /// In en, this message translates to:
  /// **'Reference: {title}'**
  String referenceWithTitle(Object title);

  /// No description provided for @actionCenterTitle.
  ///
  /// In en, this message translates to:
  /// **'Pending actions'**
  String get actionCenterTitle;

  /// No description provided for @noPendingActions.
  ///
  /// In en, this message translates to:
  /// **'No pending actions'**
  String get noPendingActions;

  /// No description provided for @clarificationNeeded.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente wants to confirm'**
  String get clarificationNeeded;

  /// No description provided for @clarificationTextHint.
  ///
  /// In en, this message translates to:
  /// **'Type a short answer'**
  String get clarificationTextHint;

  /// No description provided for @clarificationTextRequired.
  ///
  /// In en, this message translates to:
  /// **'Add a short answer first'**
  String get clarificationTextRequired;

  /// No description provided for @clarificationAnswered.
  ///
  /// In en, this message translates to:
  /// **'Answered'**
  String get clarificationAnswered;

  /// No description provided for @clarificationAnswerPrefix.
  ///
  /// In en, this message translates to:
  /// **'Answer: {answer}'**
  String clarificationAnswerPrefix(Object answer);

  /// No description provided for @answerSaved.
  ///
  /// In en, this message translates to:
  /// **'Answer saved'**
  String get answerSaved;

  /// No description provided for @clarificationOtherAnswer.
  ///
  /// In en, this message translates to:
  /// **'Manual input'**
  String get clarificationOtherAnswer;

  /// No description provided for @clarificationNotSure.
  ///
  /// In en, this message translates to:
  /// **'Not sure / prefer not to say'**
  String get clarificationNotSure;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @footprintMap.
  ///
  /// In en, this message translates to:
  /// **'Footprint map'**
  String get footprintMap;

  /// No description provided for @waypointPlaces.
  ///
  /// In en, this message translates to:
  /// **'Waypoint places'**
  String get waypointPlaces;

  /// No description provided for @unknownPlace.
  ///
  /// In en, this message translates to:
  /// **'Unknown place'**
  String get unknownPlace;

  /// No description provided for @releaseToSend.
  ///
  /// In en, this message translates to:
  /// **'Release to send'**
  String get releaseToSend;

  /// No description provided for @selectFromAlbum.
  ///
  /// In en, this message translates to:
  /// **'Select from album'**
  String get selectFromAlbum;

  /// No description provided for @clipboardPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'New clipboard'**
  String get clipboardPreviewTitle;

  /// No description provided for @clipboardPreviewImageTitle.
  ///
  /// In en, this message translates to:
  /// **'Clipboard image'**
  String get clipboardPreviewImageTitle;

  /// No description provided for @clipboardPreviewImageDescription.
  ///
  /// In en, this message translates to:
  /// **'Image ready to add'**
  String get clipboardPreviewImageDescription;

  /// No description provided for @clipboardPreviewUnprocessed.
  ///
  /// In en, this message translates to:
  /// **'Not pasted yet'**
  String get clipboardPreviewUnprocessed;

  /// No description provided for @clipboardPreviewPasteToInput.
  ///
  /// In en, this message translates to:
  /// **'Paste to input'**
  String get clipboardPreviewPasteToInput;

  /// No description provided for @clipboardPreviewAddImageToInput.
  ///
  /// In en, this message translates to:
  /// **'Add image'**
  String get clipboardPreviewAddImageToInput;

  /// No description provided for @clipboardPreviewImageFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read clipboard image'**
  String get clipboardPreviewImageFailed;

  /// No description provided for @playing.
  ///
  /// In en, this message translates to:
  /// **'Playing...'**
  String get playing;

  /// No description provided for @sendLabel.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get sendLabel;

  /// No description provided for @attachedImagesMessage.
  ///
  /// In en, this message translates to:
  /// **'Sent {count} image(s)'**
  String attachedImagesMessage(Object count);

  /// No description provided for @attachedFilesMessage.
  ///
  /// In en, this message translates to:
  /// **'Sent {count} file(s)'**
  String attachedFilesMessage(Object count);

  /// No description provided for @knowledgeItemsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String knowledgeItemsCount(int count);

  /// No description provided for @knowledgeSourceLink.
  ///
  /// In en, this message translates to:
  /// **'source'**
  String get knowledgeSourceLink;

  /// No description provided for @noTaskData.
  ///
  /// In en, this message translates to:
  /// **'No task data'**
  String get noTaskData;

  /// No description provided for @createdAtDate.
  ///
  /// In en, this message translates to:
  /// **'Created: {date}'**
  String createdAtDate(Object date);

  /// No description provided for @updatedAtDate.
  ///
  /// In en, this message translates to:
  /// **'Updated: {date}'**
  String updatedAtDate(Object date);

  /// No description provided for @durationLabel.
  ///
  /// In en, this message translates to:
  /// **'Duration: {duration}'**
  String durationLabel(Object duration);

  /// No description provided for @retryCount.
  ///
  /// In en, this message translates to:
  /// **'Retry: {count}'**
  String retryCount(Object count);

  /// No description provided for @loadDetailFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'Load detail failed, please retry later.'**
  String get loadDetailFailedRetry;

  /// No description provided for @loadFailed.
  ///
  /// In en, this message translates to:
  /// **'Load failed'**
  String get loadFailed;

  /// No description provided for @loadHistoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load history: {error}'**
  String loadHistoryFailed(Object error);

  /// No description provided for @reload.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get reload;

  /// No description provided for @aiInsightDetail.
  ///
  /// In en, this message translates to:
  /// **'Insight Detail'**
  String get aiInsightDetail;

  /// No description provided for @relatedRecordsCount.
  ///
  /// In en, this message translates to:
  /// **'Related records ({count})'**
  String relatedRecordsCount(Object count);

  /// No description provided for @noRelatedRecords.
  ///
  /// In en, this message translates to:
  /// **'No related records'**
  String get noRelatedRecords;

  /// No description provided for @useFingerprintToUnlock.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint to unlock'**
  String get useFingerprintToUnlock;

  /// No description provided for @locked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get locked;

  /// No description provided for @memexLocked.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente is locked'**
  String get memexLocked;

  /// No description provided for @calendarShortSun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get calendarShortSun;

  /// No description provided for @calendarShortMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get calendarShortMon;

  /// No description provided for @calendarShortTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get calendarShortTue;

  /// No description provided for @calendarShortWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get calendarShortWed;

  /// No description provided for @calendarShortThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get calendarShortThu;

  /// No description provided for @calendarShortFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get calendarShortFri;

  /// No description provided for @calendarShortSat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get calendarShortSat;

  /// No description provided for @calendarPreviousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get calendarPreviousMonth;

  /// No description provided for @calendarNextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get calendarNextMonth;

  /// No description provided for @calendarOnThisDay.
  ///
  /// In en, this message translates to:
  /// **'On this day'**
  String get calendarOnThisDay;

  /// No description provided for @calendarYearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 year ago} other{{count} years ago}}'**
  String calendarYearsAgo(int count);

  /// No description provided for @noRecordsOnDate.
  ///
  /// In en, this message translates to:
  /// **'No records on {date}'**
  String noRecordsOnDate(Object date);

  /// No description provided for @footprintPath.
  ///
  /// In en, this message translates to:
  /// **'Footprint path'**
  String get footprintPath;

  /// No description provided for @lifeCompositionTable.
  ///
  /// In en, this message translates to:
  /// **'Life composition'**
  String get lifeCompositionTable;

  /// No description provided for @emotionReframe.
  ///
  /// In en, this message translates to:
  /// **'Emotion reframe'**
  String get emotionReframe;

  /// No description provided for @chronicleOfThings.
  ///
  /// In en, this message translates to:
  /// **'Chronicle of things'**
  String get chronicleOfThings;

  /// No description provided for @goalProgress.
  ///
  /// In en, this message translates to:
  /// **'Goal progress'**
  String get goalProgress;

  /// No description provided for @trendChart.
  ///
  /// In en, this message translates to:
  /// **'Trend chart'**
  String get trendChart;

  /// No description provided for @comparisonChart.
  ///
  /// In en, this message translates to:
  /// **'Comparison chart'**
  String get comparisonChart;

  /// No description provided for @todayTimeFlow.
  ///
  /// In en, this message translates to:
  /// **'Today\'s time flow'**
  String get todayTimeFlow;

  /// No description provided for @aiInputHint.
  ///
  /// In en, this message translates to:
  /// **'Whether it\'s memories or the present, I\'m here...'**
  String get aiInputHint;

  /// No description provided for @contentNoticeCaption.
  ///
  /// In en, this message translates to:
  /// **'Do not record client data, accounts or bank documents.'**
  String get contentNoticeCaption;

  /// No description provided for @contentNoticeSettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'This app is a personal diary. Do not type or import sensitive work or bank content.'**
  String get contentNoticeSettingsDesc;

  /// No description provided for @refreshSuperAgentStateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear Segunda Mente Agent context'**
  String get refreshSuperAgentStateTooltip;

  /// No description provided for @refreshSuperAgentStateTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear Segunda Mente Agent history context?'**
  String get refreshSuperAgentStateTitle;

  /// No description provided for @refreshSuperAgentStateMessage.
  ///
  /// In en, this message translates to:
  /// **'The visible chat history will stay, but Segunda Mente Agent\'s historical runtime context will be cleared and future replies will start from a fresh context. Persistent memory, knowledge base files, cards, and other saved data are not affected. Use this when Segunda Mente Agent keeps behaving abnormally. Continue?'**
  String get refreshSuperAgentStateMessage;

  /// No description provided for @refreshSuperAgentStateActiveRunMessage.
  ///
  /// In en, this message translates to:
  /// **'Wait until the current Segunda Mente Agent message finishes before clearing context.'**
  String get refreshSuperAgentStateActiveRunMessage;

  /// No description provided for @refreshSuperAgentStateSuccess.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente Agent context cleared'**
  String get refreshSuperAgentStateSuccess;

  /// No description provided for @refreshSuperAgentStateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to clear Segunda Mente Agent context: {error}'**
  String refreshSuperAgentStateFailed(Object error);

  /// No description provided for @nothingHere.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get nothingHere;

  /// No description provided for @nothingHereHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the button below to create your first card'**
  String get nothingHereHint;

  /// No description provided for @agentProcessing.
  ///
  /// In en, this message translates to:
  /// **'AI is processing...'**
  String get agentProcessing;

  /// No description provided for @keepAppOpen.
  ///
  /// In en, this message translates to:
  /// **'Don\'t close the app'**
  String get keepAppOpen;

  /// No description provided for @processingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Processing...'**
  String get processingEllipsis;

  /// No description provided for @agentBackgroundTitle.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente Agent'**
  String get agentBackgroundTitle;

  /// No description provided for @agentBackgroundPausedTitle.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente Agent paused'**
  String get agentBackgroundPausedTitle;

  /// No description provided for @agentBackgroundNeedsAttentionTitle.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente Agent needs attention'**
  String get agentBackgroundNeedsAttentionTitle;

  /// No description provided for @agentBackgroundStageIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get agentBackgroundStageIdle;

  /// No description provided for @agentBackgroundStageProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get agentBackgroundStageProcessing;

  /// No description provided for @agentBackgroundStageQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get agentBackgroundStageQueued;

  /// No description provided for @agentBackgroundStageRetrying.
  ///
  /// In en, this message translates to:
  /// **'Waiting to retry'**
  String get agentBackgroundStageRetrying;

  /// No description provided for @agentBackgroundStagePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get agentBackgroundStagePaused;

  /// No description provided for @agentBackgroundStageCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get agentBackgroundStageCompleted;

  /// No description provided for @agentBackgroundStageNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get agentBackgroundStageNeedsAttention;

  /// No description provided for @agentBackgroundStageAnalyzingMedia.
  ///
  /// In en, this message translates to:
  /// **'Analyzing media'**
  String get agentBackgroundStageAnalyzingMedia;

  /// No description provided for @agentBackgroundStageGeneratingCard.
  ///
  /// In en, this message translates to:
  /// **'Generating card'**
  String get agentBackgroundStageGeneratingCard;

  /// No description provided for @agentBackgroundStageUpdatingKnowledge.
  ///
  /// In en, this message translates to:
  /// **'Updating knowledge'**
  String get agentBackgroundStageUpdatingKnowledge;

  /// No description provided for @agentBackgroundStagePreparingComment.
  ///
  /// In en, this message translates to:
  /// **'Preparing comment'**
  String get agentBackgroundStagePreparingComment;

  /// No description provided for @agentBackgroundStageRoutingFollowUps.
  ///
  /// In en, this message translates to:
  /// **'Routing follow-ups'**
  String get agentBackgroundStageRoutingFollowUps;

  /// No description provided for @agentBackgroundTaskSummary.
  ///
  /// In en, this message translates to:
  /// **'Running {running}, Pending {pending}, Retry {retrying}'**
  String agentBackgroundTaskSummary(
      Object running, Object pending, Object retrying);

  /// No description provided for @agentBackgroundTaskDetail.
  ///
  /// In en, this message translates to:
  /// **'Processing {count} queued task(s).'**
  String agentBackgroundTaskDetail(Object count);

  /// No description provided for @agentBackgroundNoTasks.
  ///
  /// In en, this message translates to:
  /// **'No background tasks.'**
  String get agentBackgroundNoTasks;

  /// No description provided for @agentBackgroundStarting.
  ///
  /// In en, this message translates to:
  /// **'Processing is starting.'**
  String get agentBackgroundStarting;

  /// No description provided for @agentBackgroundCompletedDetail.
  ///
  /// In en, this message translates to:
  /// **'All background tasks finished.'**
  String get agentBackgroundCompletedDetail;

  /// No description provided for @agentBackgroundFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Processing stopped with an error.'**
  String get agentBackgroundFailedDetail;

  /// No description provided for @agentBackgroundPausedDetail.
  ///
  /// In en, this message translates to:
  /// **'Processing is paused and will continue later.'**
  String get agentBackgroundPausedDetail;

  /// No description provided for @agentBackgroundQueuedDetail.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the next processing step.'**
  String get agentBackgroundQueuedDetail;

  /// No description provided for @agentBackgroundRetryingDetail.
  ///
  /// In en, this message translates to:
  /// **'The current step will retry automatically.'**
  String get agentBackgroundRetryingDetail;

  /// No description provided for @agentBackgroundAnalyzeMediaDetail.
  ///
  /// In en, this message translates to:
  /// **'Reading attachments and local context.'**
  String get agentBackgroundAnalyzeMediaDetail;

  /// No description provided for @agentBackgroundGeneratingCardDetail.
  ///
  /// In en, this message translates to:
  /// **'Turning the record into a timeline card.'**
  String get agentBackgroundGeneratingCardDetail;

  /// No description provided for @agentBackgroundUpdatingKnowledgeDetail.
  ///
  /// In en, this message translates to:
  /// **'Updating local knowledge and memory.'**
  String get agentBackgroundUpdatingKnowledgeDetail;

  /// No description provided for @agentBackgroundPreparingCommentDetail.
  ///
  /// In en, this message translates to:
  /// **'Preparing an assistant follow-up.'**
  String get agentBackgroundPreparingCommentDetail;

  /// No description provided for @agentBackgroundRoutingFollowUpsDetail.
  ///
  /// In en, this message translates to:
  /// **'Checking follow-up actions for this card.'**
  String get agentBackgroundRoutingFollowUpsDetail;

  /// No description provided for @agentBackgroundPausedStatus.
  ///
  /// In en, this message translates to:
  /// **'Paused - {summary}'**
  String agentBackgroundPausedStatus(Object summary);

  /// No description provided for @agentBackgroundNeedsAttentionStatus.
  ///
  /// In en, this message translates to:
  /// **'Needs attention - {summary}'**
  String agentBackgroundNeedsAttentionStatus(Object summary);

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @languageSettings.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageSettings;

  /// No description provided for @languageSettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'Change the app display language'**
  String get languageSettingsDesc;

  /// No description provided for @knowledgeNewDiscovery.
  ///
  /// In en, this message translates to:
  /// **'Knowledge new discovery'**
  String get knowledgeNewDiscovery;

  /// No description provided for @discoveredNewInsightsCount.
  ///
  /// In en, this message translates to:
  /// **'Discovered {count} new insight(s)'**
  String discoveredNewInsightsCount(Object count);

  /// No description provided for @updatedExistingInsightsCount.
  ///
  /// In en, this message translates to:
  /// **'Updated {count} existing insight(s)'**
  String updatedExistingInsightsCount(Object count);

  /// No description provided for @sectionNewInsights.
  ///
  /// In en, this message translates to:
  /// **'New insights'**
  String get sectionNewInsights;

  /// No description provided for @sectionUpdatedInsights.
  ///
  /// In en, this message translates to:
  /// **'Updated insights'**
  String get sectionUpdatedInsights;

  /// No description provided for @unnamedInsight.
  ///
  /// In en, this message translates to:
  /// **'Unnamed insight'**
  String get unnamedInsight;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @selectedLocation.
  ///
  /// In en, this message translates to:
  /// **'Selected location'**
  String get selectedLocation;

  /// No description provided for @confirmLocationName.
  ///
  /// In en, this message translates to:
  /// **'Confirm location name'**
  String get confirmLocationName;

  /// No description provided for @confirmLocationNameHint.
  ///
  /// In en, this message translates to:
  /// **'You can edit the name (coordinates stay the same)'**
  String get confirmLocationNameHint;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @inputPlaceNameHint.
  ///
  /// In en, this message translates to:
  /// **'Enter place name...'**
  String get inputPlaceNameHint;

  /// No description provided for @currentCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Coordinates: {lat}, {lng}'**
  String currentCoordinates(Object lat, Object lng);

  /// No description provided for @confirmLocation.
  ///
  /// In en, this message translates to:
  /// **'Confirm location'**
  String get confirmLocation;

  /// No description provided for @welcomeToMemex.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Segunda Mente'**
  String get welcomeToMemex;

  /// No description provided for @createUserIdToStart.
  ///
  /// In en, this message translates to:
  /// **'Create your profile'**
  String get createUserIdToStart;

  /// No description provided for @userIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Your Name / Nickname'**
  String get userIdLabel;

  /// No description provided for @userIdHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your name or nickname'**
  String get userIdHint;

  /// No description provided for @pleaseEnterUserId.
  ///
  /// In en, this message translates to:
  /// **'Please enter your name'**
  String get pleaseEnterUserId;

  /// No description provided for @userIdMaxLength.
  ///
  /// In en, this message translates to:
  /// **'Name must not exceed 50 characters'**
  String get userIdMaxLength;

  /// No description provided for @startUsing.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get startUsing;

  /// No description provided for @userIdTip.
  ///
  /// In en, this message translates to:
  /// **'This will be used to personalize your experience.'**
  String get userIdTip;

  /// No description provided for @setupModelConfigComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete & Go'**
  String get setupModelConfigComplete;

  /// No description provided for @aiService.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente Model Service'**
  String get aiService;

  /// No description provided for @aiModelHubTitle.
  ///
  /// In en, this message translates to:
  /// **'AI models and services'**
  String get aiModelHubTitle;

  /// No description provided for @aiModelHubSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect your own provider, such as ChatGPT by sign-in or an API key. Advanced model routing stays available when you need it.'**
  String get aiModelHubSubtitle;

  /// No description provided for @aiSetupCurrentStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Current setup'**
  String get aiSetupCurrentStatusTitle;

  /// No description provided for @dataRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'Where your data goes'**
  String get dataRouteTitle;

  /// No description provided for @dataRouteTranscription.
  ///
  /// In en, this message translates to:
  /// **'Audio transcription'**
  String get dataRouteTranscription;

  /// No description provided for @dataRouteChat.
  ///
  /// In en, this message translates to:
  /// **'Summary and chat'**
  String get dataRouteChat;

  /// No description provided for @dataRouteAudioSentTo.
  ///
  /// In en, this message translates to:
  /// **'Audio is sent to {host}.'**
  String dataRouteAudioSentTo(String host);

  /// No description provided for @dataRouteTextSentTo.
  ///
  /// In en, this message translates to:
  /// **'Text is sent to {host}.'**
  String dataRouteTextSentTo(String host);

  /// No description provided for @dataRouteModel.
  ///
  /// In en, this message translates to:
  /// **'{provider} · {model}'**
  String dataRouteModel(String provider, String model);

  /// No description provided for @dataRouteNone.
  ///
  /// In en, this message translates to:
  /// **'No model is set up, so nothing is sent.'**
  String get dataRouteNone;

  /// No description provided for @aiSetupStatusNotConfiguredTitle.
  ///
  /// In en, this message translates to:
  /// **'AI service is not configured'**
  String get aiSetupStatusNotConfiguredTitle;

  /// No description provided for @aiSetupStatusNotConfiguredDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose one connection method to enable AI organization for records, media, and insights.'**
  String get aiSetupStatusNotConfiguredDescription;

  /// No description provided for @aiSetupStatusMemexTitle.
  ///
  /// In en, this message translates to:
  /// **'Using Segunda Mente official service'**
  String get aiSetupStatusMemexTitle;

  /// No description provided for @aiSetupStatusMemexDescription.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente will use the official connection and API credentials managed by your Segunda Mente account.'**
  String get aiSetupStatusMemexDescription;

  /// No description provided for @aiSetupStatusCustomTitle.
  ///
  /// In en, this message translates to:
  /// **'Using custom provider settings'**
  String get aiSetupStatusCustomTitle;

  /// No description provided for @aiSetupStatusCustomDescription.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente will use your configured provider credentials and model role selections.'**
  String get aiSetupStatusCustomDescription;

  /// No description provided for @aiSetupChooseConnectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a connection method'**
  String get aiSetupChooseConnectionTitle;

  /// No description provided for @aiSetupChooseConnectionDescription.
  ///
  /// In en, this message translates to:
  /// **'Start with the path that matches how you want Segunda Mente to access AI models.'**
  String get aiSetupChooseConnectionDescription;

  /// No description provided for @aiSetupOfficialRouteDescription.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Segunda Mente to use the official AI service.'**
  String get aiSetupOfficialRouteDescription;

  /// No description provided for @aiSetupCustomRouteDescription.
  ///
  /// In en, this message translates to:
  /// **'Add your own provider and API key.'**
  String get aiSetupCustomRouteDescription;

  /// No description provided for @modelRolesTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose primary model'**
  String get modelRolesTitle;

  /// No description provided for @textModelRoleTitle.
  ///
  /// In en, this message translates to:
  /// **'Primary model'**
  String get textModelRoleTitle;

  /// No description provided for @aiSetupAdvancedCustomizationDescription.
  ///
  /// In en, this message translates to:
  /// **'For power users who want individual agents to use different providers or model configs.'**
  String get aiSetupAdvancedCustomizationDescription;

  /// No description provided for @locationProviderSettings.
  ///
  /// In en, this message translates to:
  /// **'Location provider'**
  String get locationProviderSettings;

  /// No description provided for @speechProviderSettings.
  ///
  /// In en, this message translates to:
  /// **'Speech transcription'**
  String get speechProviderSettings;

  /// No description provided for @advancedAgentModelAssignments.
  ///
  /// In en, this message translates to:
  /// **'Agent model assignments'**
  String get advancedAgentModelAssignments;

  /// No description provided for @openAdvancedAgentModelAssignments.
  ///
  /// In en, this message translates to:
  /// **'Override individual agents'**
  String get openAdvancedAgentModelAssignments;

  /// No description provided for @aiServiceMemexRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect through Segunda Mente'**
  String get aiServiceMemexRouteTitle;

  /// No description provided for @aiServiceCustomApiRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'I have an API key'**
  String get aiServiceCustomApiRouteTitle;

  /// No description provided for @enableAiService.
  ///
  /// In en, this message translates to:
  /// **'Connect with Segunda Mente'**
  String get enableAiService;

  /// No description provided for @aiServiceReadyToast.
  ///
  /// In en, this message translates to:
  /// **'AI organization is on'**
  String get aiServiceReadyToast;

  /// No description provided for @aiServiceSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'If you do not have an API key, use a Segunda Mente account to connect to mainstream model services.'**
  String get aiServiceSettingsDescription;

  /// No description provided for @skipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get skipForNow;

  /// No description provided for @clearAuth.
  ///
  /// In en, this message translates to:
  /// **'Clear auth'**
  String get clearAuth;

  /// No description provided for @authorizing.
  ///
  /// In en, this message translates to:
  /// **'Authorizing...'**
  String get authorizing;

  /// No description provided for @authFailed.
  ///
  /// In en, this message translates to:
  /// **'Auth failed: {error}'**
  String authFailed(Object error);

  /// No description provided for @authorized.
  ///
  /// In en, this message translates to:
  /// **'Authorized'**
  String get authorized;

  /// No description provided for @authorizedAs.
  ///
  /// In en, this message translates to:
  /// **'Authorized as {email}'**
  String authorizedAs(Object email);

  /// No description provided for @authorizedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Authorized successfully'**
  String get authorizedSuccessfully;

  /// No description provided for @reAuthorize.
  ///
  /// In en, this message translates to:
  /// **'Re-authorize'**
  String get reAuthorize;

  /// No description provided for @authorizeWithOpenAi.
  ///
  /// In en, this message translates to:
  /// **'Authorize with OpenAI'**
  String get authorizeWithOpenAi;

  /// No description provided for @authorizeWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Authorize with Google'**
  String get authorizeWithGoogle;

  /// No description provided for @config.
  ///
  /// In en, this message translates to:
  /// **'Config'**
  String get config;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @reminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get reminders;

  /// No description provided for @writeToSystemFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to write to system'**
  String get writeToSystemFailed;

  /// No description provided for @permissionRequired.
  ///
  /// In en, this message translates to:
  /// **'{name} permission required'**
  String permissionRequired(Object name);

  /// No description provided for @permissionRationale.
  ///
  /// In en, this message translates to:
  /// **'Please allow the app to access your {name} in Settings so we can create it for you.'**
  String permissionRationale(Object name);

  /// No description provided for @goToSettings.
  ///
  /// In en, this message translates to:
  /// **'Go to Settings'**
  String get goToSettings;

  /// No description provided for @unknownAction.
  ///
  /// In en, this message translates to:
  /// **'Unknown action'**
  String get unknownAction;

  /// No description provided for @discoveredCalendarEvent.
  ///
  /// In en, this message translates to:
  /// **'Calendar event awaiting confirmation'**
  String get discoveredCalendarEvent;

  /// No description provided for @discoveredReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder awaiting confirmation'**
  String get discoveredReminder;

  /// No description provided for @addToCalendar.
  ///
  /// In en, this message translates to:
  /// **'Add to calendar'**
  String get addToCalendar;

  /// No description provided for @addToReminders.
  ///
  /// In en, this message translates to:
  /// **'Add to reminders'**
  String get addToReminders;

  /// No description provided for @systemActionPendingExplanation.
  ///
  /// In en, this message translates to:
  /// **'Not added yet. Tap below to request permission and add it to your device.'**
  String get systemActionPendingExplanation;

  /// No description provided for @addedToSuccess.
  ///
  /// In en, this message translates to:
  /// **'Successfully added to {target}'**
  String addedToSuccess(Object target);

  /// No description provided for @ignore.
  ///
  /// In en, this message translates to:
  /// **'Ignore'**
  String get ignore;

  /// No description provided for @confirmDelete.
  ///
  /// In en, this message translates to:
  /// **'Confirm delete'**
  String get confirmDelete;

  /// No description provided for @confirmDeleteSessionMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete this conversation? This cannot be undone.'**
  String get confirmDeleteSessionMessage;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteSuccess.
  ///
  /// In en, this message translates to:
  /// **'Deleted successfully'**
  String get deleteSuccess;

  /// No description provided for @deleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Delete failed: {error}'**
  String deleteFailed(Object error);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} days ago'**
  String daysAgo(Object count);

  /// No description provided for @chatHistory.
  ///
  /// In en, this message translates to:
  /// **'Chat history'**
  String get chatHistory;

  /// No description provided for @enterFullScreenTooltip.
  ///
  /// In en, this message translates to:
  /// **'Enter full screen'**
  String get enterFullScreenTooltip;

  /// No description provided for @exitFullScreenTooltip.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get exitFullScreenTooltip;

  /// No description provided for @noConversations.
  ///
  /// In en, this message translates to:
  /// **'No conversations'**
  String get noConversations;

  /// No description provided for @loadSessionListFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load session list: {error}'**
  String loadSessionListFailed(Object error);

  /// No description provided for @yesterdayAt.
  ///
  /// In en, this message translates to:
  /// **'Yesterday {time}'**
  String yesterdayAt(Object time);

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get newChat;

  /// No description provided for @messageCount.
  ///
  /// In en, this message translates to:
  /// **'{count} messages'**
  String messageCount(Object count);

  /// No description provided for @organize.
  ///
  /// In en, this message translates to:
  /// **'Organize'**
  String get organize;

  /// No description provided for @pkmCategoryProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get pkmCategoryProject;

  /// No description provided for @pkmCategoryProjectSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What has a goal and an end date.'**
  String get pkmCategoryProjectSubtitle;

  /// No description provided for @pkmCategoryArea.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get pkmCategoryArea;

  /// No description provided for @pkmCategoryAreaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What you look after all the time.'**
  String get pkmCategoryAreaSubtitle;

  /// No description provided for @pkmCategoryResource.
  ///
  /// In en, this message translates to:
  /// **'Resource'**
  String get pkmCategoryResource;

  /// No description provided for @pkmCategoryResourceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Subjects you like or may use later.'**
  String get pkmCategoryResourceSubtitle;

  /// No description provided for @pkmCategoryArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get pkmCategoryArchive;

  /// No description provided for @pkmCategoryArchiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What is finished or on pause.'**
  String get pkmCategoryArchiveSubtitle;

  /// No description provided for @recentChanges.
  ///
  /// In en, this message translates to:
  /// **'Recent changes'**
  String get recentChanges;

  /// No description provided for @noRecentChangesInThreeDays.
  ///
  /// In en, this message translates to:
  /// **'Nothing kept here yet'**
  String get noRecentChangesInThreeDays;

  /// No description provided for @unpinned.
  ///
  /// In en, this message translates to:
  /// **'Unpinned'**
  String get unpinned;

  /// No description provided for @pinnedStyle.
  ///
  /// In en, this message translates to:
  /// **'Style pinned'**
  String get pinnedStyle;

  /// No description provided for @pinnedDocuments.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get pinnedDocuments;

  /// No description provided for @pinDocument.
  ///
  /// In en, this message translates to:
  /// **'Pin document'**
  String get pinDocument;

  /// No description provided for @unpinDocument.
  ///
  /// In en, this message translates to:
  /// **'Unpin document'**
  String get unpinDocument;

  /// No description provided for @operationFailed.
  ///
  /// In en, this message translates to:
  /// **'Operation failed: {error}'**
  String operationFailed(Object error);

  /// No description provided for @sortUpdated.
  ///
  /// In en, this message translates to:
  /// **'Sort order updated'**
  String get sortUpdated;

  /// No description provided for @sortSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save sort: {error}'**
  String sortSaveFailed(Object error);

  /// No description provided for @insightCardDeleted.
  ///
  /// In en, this message translates to:
  /// **'Insight card deleted'**
  String get insightCardDeleted;

  /// No description provided for @deleteFailedShort.
  ///
  /// In en, this message translates to:
  /// **'Delete failed: {error}'**
  String deleteFailedShort(Object error);

  /// No description provided for @knowledgeInsight.
  ///
  /// In en, this message translates to:
  /// **'Knowledge insight'**
  String get knowledgeInsight;

  /// No description provided for @completeSort.
  ///
  /// In en, this message translates to:
  /// **'Complete sort'**
  String get completeSort;

  /// No description provided for @insightUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'This insight is still being generated or was updated. Refresh insights and try again later.'**
  String get insightUnavailableMessage;

  /// No description provided for @artifactOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get artifactOpen;

  /// No description provided for @updating.
  ///
  /// In en, this message translates to:
  /// **'Updating...'**
  String get updating;

  /// No description provided for @update.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get update;

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabled;

  /// No description provided for @disabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get disabled;

  /// No description provided for @confirmDeleteCharacter.
  ///
  /// In en, this message translates to:
  /// **'Delete character \"{name}\"? This cannot be undone.'**
  String confirmDeleteCharacter(Object name);

  /// No description provided for @configureAiCharacter.
  ///
  /// In en, this message translates to:
  /// **'Configure AI character'**
  String get configureAiCharacter;

  /// No description provided for @addCharacter.
  ///
  /// In en, this message translates to:
  /// **'Add character'**
  String get addCharacter;

  /// No description provided for @addCharacterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose AI characters to join your insight team. They will analyze your life data from different angles.'**
  String get addCharacterSubtitle;

  /// No description provided for @noCharacters.
  ///
  /// In en, this message translates to:
  /// **'No characters'**
  String get noCharacters;

  /// No description provided for @loadCharacterFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load characters: {error}'**
  String loadCharacterFailed(Object error);

  /// No description provided for @noTags.
  ///
  /// In en, this message translates to:
  /// **'No tags'**
  String get noTags;

  /// No description provided for @createSuccess.
  ///
  /// In en, this message translates to:
  /// **'Created successfully'**
  String get createSuccess;

  /// No description provided for @updateSuccess.
  ///
  /// In en, this message translates to:
  /// **'Updated successfully'**
  String get updateSuccess;

  /// No description provided for @saveFailed.
  ///
  /// In en, this message translates to:
  /// **'Save failed: {error}'**
  String saveFailed(Object error);

  /// No description provided for @newCharacter.
  ///
  /// In en, this message translates to:
  /// **'New character'**
  String get newCharacter;

  /// No description provided for @editCharacter.
  ///
  /// In en, this message translates to:
  /// **'Edit character'**
  String get editCharacter;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @characterName.
  ///
  /// In en, this message translates to:
  /// **'Character name'**
  String get characterName;

  /// No description provided for @characterNameHint.
  ///
  /// In en, this message translates to:
  /// **'Give your character a name'**
  String get characterNameHint;

  /// No description provided for @pleaseEnterCharacterName.
  ///
  /// In en, this message translates to:
  /// **'Please enter character name'**
  String get pleaseEnterCharacterName;

  /// No description provided for @tagsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagsLabel;

  /// No description provided for @tagsHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. wisdom, recognition, macro\nSeparate multiple tags with commas'**
  String get tagsHint;

  /// No description provided for @characterPersonaLabel.
  ///
  /// In en, this message translates to:
  /// **'Character persona'**
  String get characterPersonaLabel;

  /// No description provided for @characterPersonaHint.
  ///
  /// In en, this message translates to:
  /// **'Include persona, style guide, example dialogue, knowledge filters, etc.\nUse ## for section headers.'**
  String get characterPersonaHint;

  /// No description provided for @characterInterestFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Interests for automatic selection'**
  String get characterInterestFilterLabel;

  /// No description provided for @characterInterestFilterHint.
  ///
  /// In en, this message translates to:
  /// **'Topics that help the app choose this character to comment on an entry. Separate with commas.'**
  String get characterInterestFilterHint;

  /// No description provided for @pleaseEnterCharacterPersona.
  ///
  /// In en, this message translates to:
  /// **'Please enter character persona'**
  String get pleaseEnterCharacterPersona;

  /// No description provided for @permissionRequestError.
  ///
  /// In en, this message translates to:
  /// **'Permission request error: {error}'**
  String permissionRequestError(Object error);

  /// No description provided for @permissionRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Permission required'**
  String get permissionRequiredTitle;

  /// No description provided for @permissionPermanentlyDeniedMessage.
  ///
  /// In en, this message translates to:
  /// **'You have permanently denied this permission or the system requires it. Please enable it in system settings.'**
  String get permissionPermanentlyDeniedMessage;

  /// No description provided for @getting.
  ///
  /// In en, this message translates to:
  /// **'Getting...'**
  String get getting;

  /// No description provided for @unauthorized.
  ///
  /// In en, this message translates to:
  /// **'Unauthorized'**
  String get unauthorized;

  /// No description provided for @authorizedGoToSettings.
  ///
  /// In en, this message translates to:
  /// **'Authorized. Go to system settings to change.'**
  String get authorizedGoToSettings;

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @locationPermissionReason.
  ///
  /// In en, this message translates to:
  /// **'For recording places and location-related features'**
  String get locationPermissionReason;

  /// No description provided for @photos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photos;

  /// No description provided for @photosPermissionReason.
  ///
  /// In en, this message translates to:
  /// **'For selecting photos, saving generated images, etc.'**
  String get photosPermissionReason;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @cameraPermissionReason.
  ///
  /// In en, this message translates to:
  /// **'For taking photos and videos'**
  String get cameraPermissionReason;

  /// No description provided for @microphone.
  ///
  /// In en, this message translates to:
  /// **'Microphone'**
  String get microphone;

  /// No description provided for @microphonePermissionReason.
  ///
  /// In en, this message translates to:
  /// **'For voice recognition, recording, etc.'**
  String get microphonePermissionReason;

  /// No description provided for @calendarPermissionReason.
  ///
  /// In en, this message translates to:
  /// **'For recording schedule and reading calendar events'**
  String get calendarPermissionReason;

  /// No description provided for @remindersPermissionReason.
  ///
  /// In en, this message translates to:
  /// **'For recording and reading your reminders'**
  String get remindersPermissionReason;

  /// No description provided for @fitnessAndMotion.
  ///
  /// In en, this message translates to:
  /// **'Fitness & motion'**
  String get fitnessAndMotion;

  /// No description provided for @fitnessPermissionReason.
  ///
  /// In en, this message translates to:
  /// **'For recording health and motion data'**
  String get fitnessPermissionReason;

  /// No description provided for @notification.
  ///
  /// In en, this message translates to:
  /// **'Notification'**
  String get notification;

  /// No description provided for @notificationPermissionReason.
  ///
  /// In en, this message translates to:
  /// **'For sending schedule and important reminders'**
  String get notificationPermissionReason;

  /// No description provided for @memexAgentNotificationPermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep Segunda Mente Agent running in the background'**
  String get memexAgentNotificationPermissionTitle;

  /// No description provided for @memexAgentNotificationPermissionMessage.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente Agent runs locally on your device. Notifications let Segunda Mente show progress and keep processing after you leave the app or turn off the screen. If notifications are off, keep Segunda Mente open in the foreground until the task finishes.'**
  String get memexAgentNotificationPermissionMessage;

  /// No description provided for @loadDetailFailedRetryShort.
  ///
  /// In en, this message translates to:
  /// **'Load detail failed, please retry later.'**
  String get loadDetailFailedRetryShort;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @estimatedCost.
  ///
  /// In en, this message translates to:
  /// **'Estimated cost'**
  String get estimatedCost;

  /// No description provided for @byAgent.
  ///
  /// In en, this message translates to:
  /// **'By Agent'**
  String get byAgent;

  /// No description provided for @timeUpdated.
  ///
  /// In en, this message translates to:
  /// **'Time updated'**
  String get timeUpdated;

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'Update failed: {error}'**
  String updateFailed(Object error);

  /// No description provided for @locationUpdated.
  ///
  /// In en, this message translates to:
  /// **'Location updated'**
  String get locationUpdated;

  /// No description provided for @confirmDeleteCardMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete this card? This cannot be undone.'**
  String get confirmDeleteCardMessage;

  /// No description provided for @cardDetailNotFound.
  ///
  /// In en, this message translates to:
  /// **'Card detail not found'**
  String get cardDetailNotFound;

  /// No description provided for @saySomething.
  ///
  /// In en, this message translates to:
  /// **'Say something...'**
  String get saySomething;

  /// No description provided for @relatedMemories.
  ///
  /// In en, this message translates to:
  /// **'Related memories'**
  String get relatedMemories;

  /// No description provided for @viewMore.
  ///
  /// In en, this message translates to:
  /// **'View more'**
  String get viewMore;

  /// No description provided for @relatedRecords.
  ///
  /// In en, this message translates to:
  /// **'Related records'**
  String get relatedRecords;

  /// No description provided for @reply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get reply;

  /// No description provided for @commentReplyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String commentReplyingTo(String name);

  /// No description provided for @commentCancelReply.
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get commentCancelReply;

  /// No description provided for @replySent.
  ///
  /// In en, this message translates to:
  /// **'Reply sent'**
  String get replySent;

  /// No description provided for @insightTemplateGalleryTitle.
  ///
  /// In en, this message translates to:
  /// **'Insight card templates'**
  String get insightTemplateGalleryTitle;

  /// No description provided for @timelineTemplateGalleryTitle.
  ///
  /// In en, this message translates to:
  /// **'Timeline card templates'**
  String get timelineTemplateGalleryTitle;

  /// No description provided for @timelineFilterAll.
  ///
  /// In en, this message translates to:
  /// **'ALL'**
  String get timelineFilterAll;

  /// No description provided for @timelineFilterFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get timelineFilterFavorites;

  /// No description provided for @addToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get addToFavorites;

  /// No description provided for @removeFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFromFavorites;

  /// No description provided for @favoriteEntry.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get favoriteEntry;

  /// No description provided for @favoritesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No favorite entries yet'**
  String get favoritesEmptyTitle;

  /// No description provided for @favoritesEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Bookmark entries from their detail view to find them here.'**
  String get favoritesEmptyHint;

  /// No description provided for @insights.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get insights;

  /// No description provided for @memoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get memoryTitle;

  /// No description provided for @longTermProfile.
  ///
  /// In en, this message translates to:
  /// **'Long-term Profile'**
  String get longTermProfile;

  /// No description provided for @recentBuffer.
  ///
  /// In en, this message translates to:
  /// **'Recent Buffer'**
  String get recentBuffer;

  /// No description provided for @agentConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Agent Configuration'**
  String get agentConfiguration;

  /// No description provided for @resetToDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset to Defaults'**
  String get resetToDefaults;

  /// No description provided for @resetAllAgentConfigurationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset All Agent Configurations'**
  String get resetAllAgentConfigurationsTitle;

  /// No description provided for @resetAllAgentConfigurationsMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to reset all agent configurations to their default values? This action cannot be undone.'**
  String get resetAllAgentConfigurationsMessage;

  /// No description provided for @resetButton.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetButton;

  /// No description provided for @loadDataFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load data: {error}'**
  String loadDataFailed(Object error);

  /// No description provided for @saveConfigFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save config: {error}'**
  String saveConfigFailed(Object error);

  /// No description provided for @selectLlmClient.
  ///
  /// In en, this message translates to:
  /// **'Select LLM Client:'**
  String get selectLlmClient;

  /// No description provided for @agentConfigurationsReset.
  ///
  /// In en, this message translates to:
  /// **'Agent configurations reset'**
  String get agentConfigurationsReset;

  /// No description provided for @resetFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to reset: {error}'**
  String resetFailed(Object error);

  /// No description provided for @modelConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Model Configuration'**
  String get modelConfiguration;

  /// No description provided for @resetAllConfigurationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset All Configurations'**
  String get resetAllConfigurationsTitle;

  /// No description provided for @resetAllModelConfigurationsMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to reset all model configurations to their default values? This action cannot be undone.'**
  String get resetAllModelConfigurationsMessage;

  /// No description provided for @modelConfigurationsReset.
  ///
  /// In en, this message translates to:
  /// **'Model configurations reset'**
  String get modelConfigurationsReset;

  /// No description provided for @cannotDeleteDefaultConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Cannot delete default configuration'**
  String get cannotDeleteDefaultConfiguration;

  /// No description provided for @cannotDeleteConfigurationTitle.
  ///
  /// In en, this message translates to:
  /// **'Cannot Delete Configuration'**
  String get cannotDeleteConfigurationTitle;

  /// No description provided for @configUsedByAgentsMessage.
  ///
  /// In en, this message translates to:
  /// **'This configuration is currently used by the following agents:\n\n{agentList}\n\nPlease reassign these agents before deleting.'**
  String configUsedByAgentsMessage(Object agentList);

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @deleteConfigurationTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Configuration'**
  String get deleteConfigurationTitle;

  /// No description provided for @confirmDeleteConfigMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{key}\"?'**
  String confirmDeleteConfigMessage(Object key);

  /// No description provided for @defaultLabel.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultLabel;

  /// No description provided for @setAsDefault.
  ///
  /// In en, this message translates to:
  /// **'Set as default'**
  String get setAsDefault;

  /// No description provided for @invalidJsonInExtraField.
  ///
  /// In en, this message translates to:
  /// **'Invalid JSON in Extra field'**
  String get invalidJsonInExtraField;

  /// No description provided for @keyAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'Key already exists'**
  String get keyAlreadyExists;

  /// No description provided for @resetConfigurationTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset Configuration'**
  String get resetConfigurationTitle;

  /// No description provided for @resetConfigurationMessage.
  ///
  /// In en, this message translates to:
  /// **'Reset this configuration to its initial default values? Current changes will be lost.'**
  String get resetConfigurationMessage;

  /// No description provided for @configurationResetPressSave.
  ///
  /// In en, this message translates to:
  /// **'Configuration reset. Press Save to apply.'**
  String get configurationResetPressSave;

  /// No description provided for @addConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Add Configuration'**
  String get addConfiguration;

  /// No description provided for @editConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Edit Configuration'**
  String get editConfiguration;

  /// No description provided for @duplicateConfiguration.
  ///
  /// In en, this message translates to:
  /// **'Duplicate Configuration'**
  String get duplicateConfiguration;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @keyIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Config ID'**
  String get keyIdLabel;

  /// No description provided for @keyIdHelper.
  ///
  /// In en, this message translates to:
  /// **'Name this setup, such as gemini or work-gpt.'**
  String get keyIdHelper;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @clientLabel.
  ///
  /// In en, this message translates to:
  /// **'Model provider'**
  String get clientLabel;

  /// No description provided for @providerGroupOpenAi.
  ///
  /// In en, this message translates to:
  /// **'OpenAI'**
  String get providerGroupOpenAi;

  /// No description provided for @providerGroupAnthropic.
  ///
  /// In en, this message translates to:
  /// **'Anthropic'**
  String get providerGroupAnthropic;

  /// No description provided for @providerGroupGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google'**
  String get providerGroupGoogle;

  /// No description provided for @providerGroupOthers.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get providerGroupOthers;

  /// No description provided for @providerOpenAiApiKey.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get providerOpenAiApiKey;

  /// No description provided for @providerOpenAiResponses.
  ///
  /// In en, this message translates to:
  /// **'API Key (Responses)'**
  String get providerOpenAiResponses;

  /// No description provided for @providerChatGptOauth.
  ///
  /// In en, this message translates to:
  /// **'ChatGPT Pro/Plus'**
  String get providerChatGptOauth;

  /// No description provided for @providerClaudeApiKey.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get providerClaudeApiKey;

  /// No description provided for @providerBedrockSecret.
  ///
  /// In en, this message translates to:
  /// **'Bedrock Secret'**
  String get providerBedrockSecret;

  /// No description provided for @providerGemini.
  ///
  /// In en, this message translates to:
  /// **'Gemini'**
  String get providerGemini;

  /// No description provided for @providerGeminiOauth.
  ///
  /// In en, this message translates to:
  /// **'Gemini (Google OAuth)'**
  String get providerGeminiOauth;

  /// No description provided for @providerOpenRouter.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter'**
  String get providerOpenRouter;

  /// No description provided for @providerOllama.
  ///
  /// In en, this message translates to:
  /// **'Ollama (Local)'**
  String get providerOllama;

  /// No description provided for @providerMemex.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente proxy service'**
  String get providerMemex;

  /// No description provided for @memexSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get memexSignIn;

  /// No description provided for @memexCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get memexCreateAccount;

  /// No description provided for @memexUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get memexUsername;

  /// No description provided for @memexPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get memexPassword;

  /// No description provided for @memexCreateAccountLink.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get memexCreateAccountLink;

  /// No description provided for @memexSignInLink.
  ///
  /// In en, this message translates to:
  /// **'Sign in instead'**
  String get memexSignInLink;

  /// No description provided for @memexTopUp.
  ///
  /// In en, this message translates to:
  /// **'Top up to start using Segunda Mente'**
  String get memexTopUp;

  /// No description provided for @memexTopUpSuccess.
  ///
  /// In en, this message translates to:
  /// **'Top up successful!'**
  String get memexTopUpSuccess;

  /// No description provided for @memexFillAllFields.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all fields'**
  String get memexFillAllFields;

  /// No description provided for @memexUsernameTooShort.
  ///
  /// In en, this message translates to:
  /// **'Username must be at least 6 characters'**
  String get memexUsernameTooShort;

  /// No description provided for @memexAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed'**
  String get memexAuthFailed;

  /// No description provided for @memexPaymentFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to create payment'**
  String get memexPaymentFailed;

  /// No description provided for @memexLogout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get memexLogout;

  /// No description provided for @memexTopUpButton.
  ///
  /// In en, this message translates to:
  /// **'Top up'**
  String get memexTopUpButton;

  /// No description provided for @memexTopUpChooseAmount.
  ///
  /// In en, this message translates to:
  /// **'Choose an amount'**
  String get memexTopUpChooseAmount;

  /// No description provided for @memexTopUpEstimatedRecords.
  ///
  /// In en, this message translates to:
  /// **'About {range} records'**
  String memexTopUpEstimatedRecords(Object range);

  /// No description provided for @memexTopUpPlanStarter.
  ///
  /// In en, this message translates to:
  /// **'Starter'**
  String get memexTopUpPlanStarter;

  /// No description provided for @memexTopUpPlanEveryday.
  ///
  /// In en, this message translates to:
  /// **'Everyday'**
  String get memexTopUpPlanEveryday;

  /// No description provided for @memexTopUpPlanHighVolume.
  ///
  /// In en, this message translates to:
  /// **'High volume'**
  String get memexTopUpPlanHighVolume;

  /// No description provided for @memexTopUpPlanCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom credits'**
  String get memexTopUpPlanCustom;

  /// No description provided for @memexTopUpPlanStarterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Good for trying Segunda Mente'**
  String get memexTopUpPlanStarterSubtitle;

  /// No description provided for @memexTopUpPlanEverydaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Good for regular organizing'**
  String get memexTopUpPlanEverydaySubtitle;

  /// No description provided for @memexTopUpPlanHighVolumeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Good for larger batches'**
  String get memexTopUpPlanHighVolumeSubtitle;

  /// No description provided for @memexTopUpPlanCustomSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter USD 1-10,000'**
  String get memexTopUpPlanCustomSubtitle;

  /// No description provided for @memexTopUpCustomEstimate.
  ///
  /// In en, this message translates to:
  /// **'Estimate is based on the amount entered'**
  String get memexTopUpCustomEstimate;

  /// No description provided for @memexCustomAmount.
  ///
  /// In en, this message translates to:
  /// **'Custom Amount'**
  String get memexCustomAmount;

  /// No description provided for @memexViewHistory.
  ///
  /// In en, this message translates to:
  /// **'Usage History'**
  String get memexViewHistory;

  /// No description provided for @memexBalanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Balance: {amount}'**
  String memexBalanceLabel(Object amount);

  /// No description provided for @memexConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get memexConfirmPassword;

  /// No description provided for @memexPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get memexPasswordMismatch;

  /// No description provided for @memexPayAmount.
  ///
  /// In en, this message translates to:
  /// **'Top up {amount}'**
  String memexPayAmount(Object amount);

  /// No description provided for @modelIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get modelIdLabel;

  /// No description provided for @modelIdHelper.
  ///
  /// In en, this message translates to:
  /// **'e.g. gemini-3.1-pro-preview, gpt-4o'**
  String get modelIdHelper;

  /// No description provided for @fetchingModels.
  ///
  /// In en, this message translates to:
  /// **'Fetching models...'**
  String get fetchingModels;

  /// No description provided for @fetchModelsButton.
  ///
  /// In en, this message translates to:
  /// **'Fetch Models'**
  String get fetchModelsButton;

  /// No description provided for @enterApiKeyFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter API Key first to fetch models'**
  String get enterApiKeyFirst;

  /// No description provided for @apiKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'API Key'**
  String get apiKeyLabel;

  /// No description provided for @baseUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'API endpoint'**
  String get baseUrlLabel;

  /// No description provided for @advancedSettings.
  ///
  /// In en, this message translates to:
  /// **'Advanced Settings'**
  String get advancedSettings;

  /// No description provided for @testConnectionSuccess.
  ///
  /// In en, this message translates to:
  /// **'Connection Successful'**
  String get testConnectionSuccess;

  /// No description provided for @testConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Connection Failed'**
  String get testConnectionFailed;

  /// No description provided for @testTypeText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get testTypeText;

  /// No description provided for @testTypeStreaming.
  ///
  /// In en, this message translates to:
  /// **'Stream'**
  String get testTypeStreaming;

  /// No description provided for @testTypeJson.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get testTypeJson;

  /// No description provided for @testTypeVision.
  ///
  /// In en, this message translates to:
  /// **'Vision'**
  String get testTypeVision;

  /// No description provided for @testTypeAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get testTypeAudio;

  /// No description provided for @catalogStatusSupported.
  ///
  /// In en, this message translates to:
  /// **'Supported'**
  String get catalogStatusSupported;

  /// No description provided for @catalogStatusAccessible.
  ///
  /// In en, this message translates to:
  /// **'On this account'**
  String get catalogStatusAccessible;

  /// No description provided for @catalogStatusUntested.
  ///
  /// In en, this message translates to:
  /// **'Not tested'**
  String get catalogStatusUntested;

  /// No description provided for @capabilityYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get capabilityYes;

  /// No description provided for @capabilityNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get capabilityNo;

  /// No description provided for @capabilityNotTested.
  ///
  /// In en, this message translates to:
  /// **'Not tested'**
  String get capabilityNotTested;

  /// No description provided for @capabilityMissingWarning.
  ///
  /// In en, this message translates to:
  /// **'Missing capability: {capabilities}'**
  String capabilityMissingWarning(String capabilities);

  /// No description provided for @testButton.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get testButton;

  /// No description provided for @testing.
  ///
  /// In en, this message translates to:
  /// **'Testing...'**
  String get testing;

  /// No description provided for @proxyUrlOptional.
  ///
  /// In en, this message translates to:
  /// **'Proxy URL (Optional)'**
  String get proxyUrlOptional;

  /// No description provided for @proxyUrlHelper.
  ///
  /// In en, this message translates to:
  /// **'e.g. http://127.0.0.1:7890'**
  String get proxyUrlHelper;

  /// No description provided for @temperatureLabel.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get temperatureLabel;

  /// No description provided for @topPLabel.
  ///
  /// In en, this message translates to:
  /// **'Top P'**
  String get topPLabel;

  /// No description provided for @maxTokensLabel.
  ///
  /// In en, this message translates to:
  /// **'Max Tokens'**
  String get maxTokensLabel;

  /// No description provided for @extraParamsJson.
  ///
  /// In en, this message translates to:
  /// **'Extra Params (JSON)'**
  String get extraParamsJson;

  /// No description provided for @invalidJson.
  ///
  /// In en, this message translates to:
  /// **'Invalid JSON'**
  String get invalidJson;

  /// No description provided for @warning.
  ///
  /// In en, this message translates to:
  /// **'Incomplete Setup'**
  String get warning;

  /// No description provided for @invalidConfigurationWarning.
  ///
  /// In en, this message translates to:
  /// **'The configuration is not complete yet (e.g., API Key or Model ID is missing). You can still save and configure it later. Continue?'**
  String get invalidConfigurationWarning;

  /// No description provided for @invalidModelConfigDetailed.
  ///
  /// In en, this message translates to:
  /// **'Configure an AI model in Settings to use {agentId} ({configKey}).'**
  String invalidModelConfigDetailed(Object agentId, Object configKey);

  /// No description provided for @discardChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave this page?'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesMessage.
  ///
  /// In en, this message translates to:
  /// **'If you made any changes, please save them before leaving.'**
  String get discardChangesMessage;

  /// No description provided for @discardButton.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardButton;

  /// No description provided for @chooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose Language'**
  String get chooseLanguage;

  /// No description provided for @chooseAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose Avatar'**
  String get chooseAvatar;

  /// No description provided for @configureNow.
  ///
  /// In en, this message translates to:
  /// **'Configure Now'**
  String get configureNow;

  /// No description provided for @modelNotConfiguredBanner.
  ///
  /// In en, this message translates to:
  /// **'AI model not configured yet. Set it up to unlock all features.'**
  String get modelNotConfiguredBanner;

  /// No description provided for @processingStatus.
  ///
  /// In en, this message translates to:
  /// **'Processing'**
  String get processingStatus;

  /// No description provided for @waitingForConnectionStatus.
  ///
  /// In en, this message translates to:
  /// **'Waiting for connection'**
  String get waitingForConnectionStatus;

  /// No description provided for @failedStatus.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failedStatus;

  /// No description provided for @failureReason.
  ///
  /// In en, this message translates to:
  /// **'Failure Reason'**
  String get failureReason;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error occurred'**
  String get unknownError;

  /// No description provided for @enableFitness.
  ///
  /// In en, this message translates to:
  /// **'Enable Fitness'**
  String get enableFitness;

  /// No description provided for @fitnessBannerMessage.
  ///
  /// In en, this message translates to:
  /// **'Allow fitness access to track your health and activity data.'**
  String get fitnessBannerMessage;

  /// No description provided for @fitnessDismissTitle.
  ///
  /// In en, this message translates to:
  /// **'Skip Fitness Access?'**
  String get fitnessDismissTitle;

  /// No description provided for @fitnessDismissMessage.
  ///
  /// In en, this message translates to:
  /// **'Without fitness permission, the app won\'t be able to automatically collect your health data for insights and auto-recording.'**
  String get fitnessDismissMessage;

  /// No description provided for @skipAnyway.
  ///
  /// In en, this message translates to:
  /// **'Skip Anyway'**
  String get skipAnyway;

  /// No description provided for @proModelHint.
  ///
  /// In en, this message translates to:
  /// **'This model requires a ChatGPT Pro/Plus subscription.'**
  String get proModelHint;

  /// No description provided for @searchKnowledgeBase.
  ///
  /// In en, this message translates to:
  /// **'Search knowledge base...'**
  String get searchKnowledgeBase;

  /// No description provided for @searchKnowledgeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter keyword to search file names or content'**
  String get searchKnowledgeHint;

  /// No description provided for @noSearchResults.
  ///
  /// In en, this message translates to:
  /// **'No results found for \"{query}\"'**
  String noSearchResults(Object query);

  /// No description provided for @onlyMarkdownPreview.
  ///
  /// In en, this message translates to:
  /// **'Only Markdown preview supported'**
  String get onlyMarkdownPreview;

  /// No description provided for @backupAndRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get backupAndRestore;

  /// No description provided for @manualBackupAndRestore.
  ///
  /// In en, this message translates to:
  /// **'Manual Backup & Restore'**
  String get manualBackupAndRestore;

  /// No description provided for @backupOperationInProgressNotice.
  ///
  /// In en, this message translates to:
  /// **'Please wait until the current backup or restore operation finishes.'**
  String get backupOperationInProgressNotice;

  /// No description provided for @createBackup.
  ///
  /// In en, this message translates to:
  /// **'Create Backup'**
  String get createBackup;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore Backup'**
  String get restoreBackup;

  /// No description provided for @backupDescription.
  ///
  /// In en, this message translates to:
  /// **'Pack all your data (cards, knowledge base, insights, settings) into a .memex file. Save it to iCloud Drive, Google Drive, or any location via the share sheet.'**
  String get backupDescription;

  /// No description provided for @selectBackupFile.
  ///
  /// In en, this message translates to:
  /// **'Select Backup File'**
  String get selectBackupFile;

  /// No description provided for @estimatedSize.
  ///
  /// In en, this message translates to:
  /// **'Estimated size'**
  String get estimatedSize;

  /// No description provided for @backupComplete.
  ///
  /// In en, this message translates to:
  /// **'Backup created'**
  String get backupComplete;

  /// No description provided for @backupFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup failed: {error}'**
  String backupFailed(Object error);

  /// No description provided for @confirmRestore.
  ///
  /// In en, this message translates to:
  /// **'Confirm Restore'**
  String get confirmRestore;

  /// No description provided for @confirmRestoreMessage.
  ///
  /// In en, this message translates to:
  /// **'Restoring will overwrite all current data including cards, knowledge base, insights, and settings. This cannot be undone. Continue?'**
  String get confirmRestoreMessage;

  /// No description provided for @confirmRestoreFreshInstallMessage.
  ///
  /// In en, this message translates to:
  /// **'This will restore your journal, settings, and history from this backup and finish setup.'**
  String get confirmRestoreFreshInstallMessage;

  /// No description provided for @orDivider.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get orDivider;

  /// No description provided for @restoreBackupOnboardingHint.
  ///
  /// In en, this message translates to:
  /// **'Recover your journal from a .memex file'**
  String get restoreBackupOnboardingHint;

  /// No description provided for @restoreComplete.
  ///
  /// In en, this message translates to:
  /// **'Restore complete'**
  String get restoreComplete;

  /// No description provided for @restoreRestartHint.
  ///
  /// In en, this message translates to:
  /// **'Data has been restored. The app will reload to apply all changes.'**
  String get restoreRestartHint;

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore failed: {error}'**
  String restoreFailed(Object error);

  /// No description provided for @invalidBackupFile.
  ///
  /// In en, this message translates to:
  /// **'Invalid backup file. Please select a .memex file.'**
  String get invalidBackupFile;

  /// No description provided for @automaticBackup.
  ///
  /// In en, this message translates to:
  /// **'Automatic Backup'**
  String get automaticBackup;

  /// No description provided for @backupLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get backupLocation;

  /// No description provided for @backupLocationDetails.
  ///
  /// In en, this message translates to:
  /// **'Location details'**
  String get backupLocationDetails;

  /// No description provided for @backupLocationSummary.
  ///
  /// In en, this message translates to:
  /// **'Shown in app'**
  String get backupLocationSummary;

  /// No description provided for @backupLocationFullPath.
  ///
  /// In en, this message translates to:
  /// **'Full path'**
  String get backupLocationFullPath;

  /// No description provided for @backupLocationUri.
  ///
  /// In en, this message translates to:
  /// **'Folder access URI'**
  String get backupLocationUri;

  /// No description provided for @copyBackupLocationPath.
  ///
  /// In en, this message translates to:
  /// **'Copy path'**
  String get copyBackupLocationPath;

  /// No description provided for @backupLocationCopied.
  ///
  /// In en, this message translates to:
  /// **'Backup location copied'**
  String get backupLocationCopied;

  /// No description provided for @androidBackupLocationSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected folder: {folderName}'**
  String androidBackupLocationSelected(Object folderName);

  /// No description provided for @iosICloudBackupLocation.
  ///
  /// In en, this message translates to:
  /// **'iCloud Drive > Memex > Backups'**
  String get iosICloudBackupLocation;

  /// No description provided for @iosAppDocumentsBackupLocation.
  ///
  /// In en, this message translates to:
  /// **'Files > On My iPhone > Memex > Backups'**
  String get iosAppDocumentsBackupLocation;

  /// No description provided for @autoBackupStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get autoBackupStatus;

  /// No description provided for @noAutoBackupYet.
  ///
  /// In en, this message translates to:
  /// **'No automatic backup yet'**
  String get noAutoBackupYet;

  /// No description provided for @lastBackupAt.
  ///
  /// In en, this message translates to:
  /// **'Last backup: {time}'**
  String lastBackupAt(Object time);

  /// No description provided for @autoBackupRetention.
  ///
  /// In en, this message translates to:
  /// **'Retention'**
  String get autoBackupRetention;

  /// No description provided for @autoBackupRetentionDays.
  ///
  /// In en, this message translates to:
  /// **'{days} days'**
  String autoBackupRetentionDays(Object days);

  /// No description provided for @autoBackupRetentionForever.
  ///
  /// In en, this message translates to:
  /// **'Keep forever'**
  String get autoBackupRetentionForever;

  /// No description provided for @autoBackupMaxSize.
  ///
  /// In en, this message translates to:
  /// **'Storage cap'**
  String get autoBackupMaxSize;

  /// No description provided for @createSnapshotNow.
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get createSnapshotNow;

  /// No description provided for @backupLocationMenu.
  ///
  /// In en, this message translates to:
  /// **'Change location'**
  String get backupLocationMenu;

  /// No description provided for @defaultBackupLocation.
  ///
  /// In en, this message translates to:
  /// **'Default backup folder'**
  String get defaultBackupLocation;

  /// No description provided for @defaultBackupLocationAndroidDesc.
  ///
  /// In en, this message translates to:
  /// **'Use Segunda Mente\'s app-specific external files folder. No storage permission needed.'**
  String get defaultBackupLocationAndroidDesc;

  /// No description provided for @chooseBackupLocation.
  ///
  /// In en, this message translates to:
  /// **'Choose backup folder'**
  String get chooseBackupLocation;

  /// No description provided for @chooseBackupLocationAndroidDesc.
  ///
  /// In en, this message translates to:
  /// **'Pick a folder with Android\'s system picker and grant Segunda Mente persistent access.'**
  String get chooseBackupLocationAndroidDesc;

  /// No description provided for @storedBackups.
  ///
  /// In en, this message translates to:
  /// **'Stored Backups'**
  String get storedBackups;

  /// No description provided for @noStoredBackups.
  ///
  /// In en, this message translates to:
  /// **'Automatic backups will appear here after the first snapshot.'**
  String get noStoredBackups;

  /// No description provided for @backupTypeAutoSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Automatic snapshot'**
  String get backupTypeAutoSnapshot;

  /// No description provided for @backupTypeSafetySnapshot.
  ///
  /// In en, this message translates to:
  /// **'Safety snapshot'**
  String get backupTypeSafetySnapshot;

  /// No description provided for @backupTypeManualBackup.
  ///
  /// In en, this message translates to:
  /// **'Manual backup'**
  String get backupTypeManualBackup;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @restoreThisBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore this backup'**
  String get restoreThisBackup;

  /// No description provided for @deleteThisBackup.
  ///
  /// In en, this message translates to:
  /// **'Delete this backup'**
  String get deleteThisBackup;

  /// No description provided for @confirmDeleteBackup.
  ///
  /// In en, this message translates to:
  /// **'Delete backup?'**
  String get confirmDeleteBackup;

  /// No description provided for @confirmDeleteBackupMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete {fileName}? This removes the stored backup file and cannot be undone.'**
  String confirmDeleteBackupMessage(Object fileName);

  /// No description provided for @backupDeleted.
  ///
  /// In en, this message translates to:
  /// **'Backup deleted: {fileName}'**
  String backupDeleted(Object fileName);

  /// No description provided for @backupDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete backup: {error}'**
  String backupDeleteFailed(Object error);

  /// No description provided for @creatingSafetySnapshot.
  ///
  /// In en, this message translates to:
  /// **'Creating safety snapshot...'**
  String get creatingSafetySnapshot;

  /// No description provided for @autoBackupCreated.
  ///
  /// In en, this message translates to:
  /// **'Snapshot created: {fileName}'**
  String autoBackupCreated(Object fileName);

  /// No description provided for @backupLocationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update backup location: {error}'**
  String backupLocationFailed(Object error);

  /// No description provided for @backupImportCreatedAt.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get backupImportCreatedAt;

  /// No description provided for @backupImportSourceVersion.
  ///
  /// In en, this message translates to:
  /// **'Source version'**
  String get backupImportSourceVersion;

  /// No description provided for @backupImportFlavor.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get backupImportFlavor;

  /// No description provided for @backupLegacyFormat.
  ///
  /// In en, this message translates to:
  /// **'Legacy backup (no manifest)'**
  String get backupLegacyFormat;

  /// No description provided for @restoreInProgress.
  ///
  /// In en, this message translates to:
  /// **'Restoring backup...'**
  String get restoreInProgress;

  /// No description provided for @backupProgressPackingWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Packing workspace...'**
  String get backupProgressPackingWorkspace;

  /// No description provided for @backupProgressPackingSettings.
  ///
  /// In en, this message translates to:
  /// **'Packing settings...'**
  String get backupProgressPackingSettings;

  /// No description provided for @backupProgressPackingDatabase.
  ///
  /// In en, this message translates to:
  /// **'Packing database...'**
  String get backupProgressPackingDatabase;

  /// No description provided for @backupProgressCompressing.
  ///
  /// In en, this message translates to:
  /// **'Compressing...'**
  String get backupProgressCompressing;

  /// No description provided for @backupProgressInspectingBackup.
  ///
  /// In en, this message translates to:
  /// **'Inspecting backup...'**
  String get backupProgressInspectingBackup;

  /// No description provided for @backupProgressPreparingRestore.
  ///
  /// In en, this message translates to:
  /// **'Preparing restore...'**
  String get backupProgressPreparingRestore;

  /// No description provided for @backupProgressStoppingBackgroundWork.
  ///
  /// In en, this message translates to:
  /// **'Stopping background work...'**
  String get backupProgressStoppingBackgroundWork;

  /// No description provided for @backupProgressRestoringSettings.
  ///
  /// In en, this message translates to:
  /// **'Restoring settings...'**
  String get backupProgressRestoringSettings;

  /// No description provided for @backupProgressRestoringDatabase.
  ///
  /// In en, this message translates to:
  /// **'Restoring database...'**
  String get backupProgressRestoringDatabase;

  /// No description provided for @backupProgressRestoringWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Restoring workspace...'**
  String get backupProgressRestoringWorkspace;

  /// No description provided for @backupProgressRebuildingCache.
  ///
  /// In en, this message translates to:
  /// **'Rebuilding cache...'**
  String get backupProgressRebuildingCache;

  /// No description provided for @exportAsMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Export as Markdown'**
  String get exportAsMarkdown;

  /// No description provided for @exportAsMarkdownDescription.
  ///
  /// In en, this message translates to:
  /// **'Export journal entries, knowledge notes, and referenced media as a portable .zip archive of Markdown files.'**
  String get exportAsMarkdownDescription;

  /// No description provided for @exportMarkdownComplete.
  ///
  /// In en, this message translates to:
  /// **'Markdown export ready'**
  String get exportMarkdownComplete;

  /// No description provided for @exportMarkdownEmpty.
  ///
  /// In en, this message translates to:
  /// **'There are no journal entries or knowledge notes to export yet.'**
  String get exportMarkdownEmpty;

  /// No description provided for @exportMarkdownFailed.
  ///
  /// In en, this message translates to:
  /// **'Markdown export failed: {error}'**
  String exportMarkdownFailed(Object error);

  /// No description provided for @exportMarkdownProgressScanningEntries.
  ///
  /// In en, this message translates to:
  /// **'Reading journal entries...'**
  String get exportMarkdownProgressScanningEntries;

  /// No description provided for @exportMarkdownProgressScanningKnowledge.
  ///
  /// In en, this message translates to:
  /// **'Reading knowledge notes...'**
  String get exportMarkdownProgressScanningKnowledge;

  /// No description provided for @exportMarkdownProgressPackingArchive.
  ///
  /// In en, this message translates to:
  /// **'Packing Markdown archive...'**
  String get exportMarkdownProgressPackingArchive;

  /// No description provided for @exportAsPdf.
  ///
  /// In en, this message translates to:
  /// **'Export as PDF'**
  String get exportAsPdf;

  /// No description provided for @exportAsPdfDescription.
  ///
  /// In en, this message translates to:
  /// **'Generate a readable PDF book of your journal entries for archiving, printing, or sharing.'**
  String get exportAsPdfDescription;

  /// No description provided for @exportPdfDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Export journal as PDF'**
  String get exportPdfDialogTitle;

  /// No description provided for @exportPdfRangeAll.
  ///
  /// In en, this message translates to:
  /// **'All entries'**
  String get exportPdfRangeAll;

  /// No description provided for @exportPdfRangeLast30Days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get exportPdfRangeLast30Days;

  /// No description provided for @exportPdfRangeThisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get exportPdfRangeThisYear;

  /// No description provided for @exportPdfRangeCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom date range'**
  String get exportPdfRangeCustom;

  /// No description provided for @exportPdfStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get exportPdfStartDate;

  /// No description provided for @exportPdfEndDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get exportPdfEndDate;

  /// No description provided for @exportPdfAction.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get exportPdfAction;

  /// No description provided for @exportPdfComplete.
  ///
  /// In en, this message translates to:
  /// **'PDF export ready'**
  String get exportPdfComplete;

  /// No description provided for @exportPdfEmpty.
  ///
  /// In en, this message translates to:
  /// **'No journal entries found for the selected period.'**
  String get exportPdfEmpty;

  /// No description provided for @exportPdfFailed.
  ///
  /// In en, this message translates to:
  /// **'PDF export failed: {error}'**
  String exportPdfFailed(Object error);

  /// No description provided for @exportPdfProgressScanningEntries.
  ///
  /// In en, this message translates to:
  /// **'Reading journal entries...'**
  String get exportPdfProgressScanningEntries;

  /// No description provided for @exportPdfProgressCompilingPdf.
  ///
  /// In en, this message translates to:
  /// **'Generating PDF book...'**
  String get exportPdfProgressCompilingPdf;

  /// No description provided for @exportPdfProgressWritingFile.
  ///
  /// In en, this message translates to:
  /// **'Saving PDF file...'**
  String get exportPdfProgressWritingFile;

  /// No description provided for @dataStorage.
  ///
  /// In en, this message translates to:
  /// **'Data Storage'**
  String get dataStorage;

  /// No description provided for @dataStorageDescriptionAndroid.
  ///
  /// In en, this message translates to:
  /// **'Choose a custom folder to store your workspace. Data is kept when you reinstall the app.'**
  String get dataStorageDescriptionAndroid;

  /// No description provided for @dataStorageDescriptionIOS.
  ///
  /// In en, this message translates to:
  /// **'Turn on iCloud to sync your workspace across devices and keep data when you reinstall the app.'**
  String get dataStorageDescriptionIOS;

  /// No description provided for @storageLocationApp.
  ///
  /// In en, this message translates to:
  /// **'App storage'**
  String get storageLocationApp;

  /// No description provided for @storageLocationAppDesc.
  ///
  /// In en, this message translates to:
  /// **'Data is stored inside the app and will be removed when you uninstall.'**
  String get storageLocationAppDesc;

  /// No description provided for @storageLocationCustom.
  ///
  /// In en, this message translates to:
  /// **'Device storage (custom folder)'**
  String get storageLocationCustom;

  /// No description provided for @storageLocationCustomDesc.
  ///
  /// In en, this message translates to:
  /// **'Store data in a folder you choose. Data persists across reinstall if the folder remains.'**
  String get storageLocationCustomDesc;

  /// No description provided for @storageLocationICloud.
  ///
  /// In en, this message translates to:
  /// **'Store in iCloud'**
  String get storageLocationICloud;

  /// No description provided for @storageLocationICloudDesc.
  ///
  /// In en, this message translates to:
  /// **'Sync your workspace across Apple devices. Data stays after reinstall.'**
  String get storageLocationICloudDesc;

  /// No description provided for @storageLocationCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current: {location}'**
  String storageLocationCurrent(Object location);

  /// No description provided for @icloudRequiresCapability.
  ///
  /// In en, this message translates to:
  /// **'Sign in to iCloud and turn on iCloud Drive to use iCloud storage.'**
  String get icloudRequiresCapability;

  /// No description provided for @loadingFromICloud.
  ///
  /// In en, this message translates to:
  /// **'Restoring data from iCloud…'**
  String get loadingFromICloud;

  /// No description provided for @switchingToICloud.
  ///
  /// In en, this message translates to:
  /// **'Switching to iCloud storage…'**
  String get switchingToICloud;

  /// No description provided for @switchingStorage.
  ///
  /// In en, this message translates to:
  /// **'Switching storage…'**
  String get switchingStorage;

  /// No description provided for @storageSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not switch storage location. Your current storage was kept.'**
  String get storageSwitchFailed;

  /// No description provided for @customFolderAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'Cannot read or write this folder. Please grant storage permission or choose another location.'**
  String get customFolderAccessDenied;

  /// No description provided for @configured.
  ///
  /// In en, this message translates to:
  /// **'Configured'**
  String get configured;

  /// No description provided for @apiKeyNotSet.
  ///
  /// In en, this message translates to:
  /// **'API Key not set — tap to configure'**
  String get apiKeyNotSet;

  /// No description provided for @aiGeneratedLabel.
  ///
  /// In en, this message translates to:
  /// **'AI Generated'**
  String get aiGeneratedLabel;

  /// No description provided for @sourceTraceWithCount.
  ///
  /// In en, this message translates to:
  /// **'SOURCE TRACE ({count})'**
  String sourceTraceWithCount(Object count);

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountDesc.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete all local data and reset the app.'**
  String get deleteAccountDesc;

  /// No description provided for @deleteAccountBusySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for background tasks to finish...'**
  String get deleteAccountBusySubtitle;

  /// No description provided for @deleteAccountConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Account?'**
  String get deleteAccountConfirmTitle;

  /// No description provided for @deleteAccountConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete all your data including timeline cards, knowledge base, recordings, and settings. This action cannot be undone.'**
  String get deleteAccountConfirmMessage;

  /// No description provided for @deleteAccountTypeName.
  ///
  /// In en, this message translates to:
  /// **'Type \"{name}\" to confirm'**
  String deleteAccountTypeName(Object name);

  /// No description provided for @deleteAccountTypeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter your username to confirm'**
  String get deleteAccountTypeHint;

  /// No description provided for @deleteAccountInProgress.
  ///
  /// In en, this message translates to:
  /// **'Waiting for background tasks before deleting your account...'**
  String get deleteAccountInProgress;

  /// No description provided for @deleteAccountNotRemovedHint.
  ///
  /// In en, this message translates to:
  /// **'Your data has not been removed yet.'**
  String get deleteAccountNotRemovedHint;

  /// No description provided for @clearTokenInProgress.
  ///
  /// In en, this message translates to:
  /// **'Waiting for background tasks before clearing the user...'**
  String get clearTokenInProgress;

  /// No description provided for @clearTokenNotClearedHint.
  ///
  /// In en, this message translates to:
  /// **'Your current session has not been signed out yet.'**
  String get clearTokenNotClearedHint;

  /// No description provided for @backgroundTasksStillRunningError.
  ///
  /// In en, this message translates to:
  /// **'Some background tasks are still finishing. Try again in a moment.'**
  String get backgroundTasksStillRunningError;

  /// No description provided for @workspaceTeardownGenericError.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the operation right now. Try again in a moment.'**
  String get workspaceTeardownGenericError;

  /// No description provided for @llmConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Data Sharing Consent'**
  String get llmConsentTitle;

  /// No description provided for @llmConsentMessage.
  ///
  /// In en, this message translates to:
  /// **'To enable AI features, Segunda Mente needs to send your data to {provider} for processing. This includes:\n\n• Text you enter (notes, voice transcriptions)\n• Photo metadata and extracted text (OCR)\n• Health and fitness summaries\n• Timeline card content\n\nYour data is sent directly from your device to {provider}. Segunda Mente does not store or relay your data through any other server.\n\nPlease review {provider}\'s privacy policy for how they handle your data.\n\nDo you agree to send your data to {provider} for AI processing?'**
  String llmConsentMessage(Object provider);

  /// No description provided for @llmConsentAgree.
  ///
  /// In en, this message translates to:
  /// **'I Agree'**
  String get llmConsentAgree;

  /// No description provided for @llmConsentDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get llmConsentDecline;

  /// No description provided for @customAgents.
  ///
  /// In en, this message translates to:
  /// **'Custom Agents'**
  String get customAgents;

  /// No description provided for @noCustomAgents.
  ///
  /// In en, this message translates to:
  /// **'No custom agents configured.'**
  String get noCustomAgents;

  /// No description provided for @deleteAgent.
  ///
  /// In en, this message translates to:
  /// **'Delete Agent'**
  String get deleteAgent;

  /// No description provided for @deleteAgentConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete custom agent \"{name}\"?'**
  String deleteAgentConfirm(Object name);

  /// No description provided for @deleted.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get deleted;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @newAgent.
  ///
  /// In en, this message translates to:
  /// **'New Agent'**
  String get newAgent;

  /// No description provided for @editAgent.
  ///
  /// In en, this message translates to:
  /// **'Edit Agent'**
  String get editAgent;

  /// No description provided for @agentName.
  ///
  /// In en, this message translates to:
  /// **'Agent Name'**
  String get agentName;

  /// No description provided for @agentNameHint.
  ///
  /// In en, this message translates to:
  /// **'my-custom-agent'**
  String get agentNameHint;

  /// No description provided for @agentNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get agentNameRequired;

  /// No description provided for @agentNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Only letters, digits, and hyphens'**
  String get agentNameInvalid;

  /// No description provided for @agentNameExists.
  ///
  /// In en, this message translates to:
  /// **'Name already exists'**
  String get agentNameExists;

  /// No description provided for @hostAgentType.
  ///
  /// In en, this message translates to:
  /// **'Host Agent Type'**
  String get hostAgentType;

  /// No description provided for @skillDirectory.
  ///
  /// In en, this message translates to:
  /// **'Skill Directory'**
  String get skillDirectory;

  /// No description provided for @skillDirInvalid.
  ///
  /// In en, this message translates to:
  /// **'Must be a relative path (no leading / or ..)'**
  String get skillDirInvalid;

  /// No description provided for @workingDirectory.
  ///
  /// In en, this message translates to:
  /// **'Working Directory (optional)'**
  String get workingDirectory;

  /// No description provided for @workingDirectoryHint.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for workspace default'**
  String get workingDirectoryHint;

  /// No description provided for @llmConfig.
  ///
  /// In en, this message translates to:
  /// **'LLM Config'**
  String get llmConfig;

  /// No description provided for @eventType.
  ///
  /// In en, this message translates to:
  /// **'Event Type'**
  String get eventType;

  /// No description provided for @executionMode.
  ///
  /// In en, this message translates to:
  /// **'Execution Mode'**
  String get executionMode;

  /// No description provided for @executionModeAsync.
  ///
  /// In en, this message translates to:
  /// **'Async'**
  String get executionModeAsync;

  /// No description provided for @executionModeSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get executionModeSync;

  /// No description provided for @dependsOn.
  ///
  /// In en, this message translates to:
  /// **'Depends On'**
  String get dependsOn;

  /// No description provided for @dependsOnHint.
  ///
  /// In en, this message translates to:
  /// **'Select dependencies'**
  String get dependsOnHint;

  /// No description provided for @priority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get priority;

  /// No description provided for @maxRetries.
  ///
  /// In en, this message translates to:
  /// **'Max Retries'**
  String get maxRetries;

  /// No description provided for @systemPromptLabel.
  ///
  /// In en, this message translates to:
  /// **'System Prompt (optional)'**
  String get systemPromptLabel;

  /// No description provided for @systemPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Additional instructions appended to host agent prompt'**
  String get systemPromptHint;

  /// No description provided for @eventSerializer.
  ///
  /// In en, this message translates to:
  /// **'Event Serializer'**
  String get eventSerializer;

  /// No description provided for @eventSerializerDefault.
  ///
  /// In en, this message translates to:
  /// **'Default (XML)'**
  String get eventSerializerDefault;

  /// No description provided for @enabledLabel.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabledLabel;

  /// No description provided for @skillsManagement.
  ///
  /// In en, this message translates to:
  /// **'Skills Management'**
  String get skillsManagement;

  /// No description provided for @skillsManagementEmpty.
  ///
  /// In en, this message translates to:
  /// **'No skills yet'**
  String get skillsManagementEmpty;

  /// No description provided for @skillsUnsavedLabel.
  ///
  /// In en, this message translates to:
  /// **'Unsaved'**
  String get skillsUnsavedLabel;

  /// No description provided for @skillsUserNotFound.
  ///
  /// In en, this message translates to:
  /// **'No active user session found. Sign in and try again.'**
  String get skillsUserNotFound;

  /// No description provided for @skillsDirectoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this skills folder.'**
  String get skillsDirectoryLoadFailed;

  /// No description provided for @skillsFileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read this skill file.'**
  String get skillsFileLoadFailed;

  /// No description provided for @downloadSkill.
  ///
  /// In en, this message translates to:
  /// **'Download Skill'**
  String get downloadSkill;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading...'**
  String get downloading;

  /// No description provided for @downloadSuccess.
  ///
  /// In en, this message translates to:
  /// **'Skill downloaded successfully'**
  String get downloadSuccess;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed: {error}'**
  String downloadFailed(Object error);

  /// No description provided for @deleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm Delete'**
  String get deleteConfirm;

  /// No description provided for @deleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{name}\"?'**
  String deleteConfirmMessage(String name);

  /// No description provided for @invalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid URL'**
  String get invalidUrl;

  /// No description provided for @urlHint.
  ///
  /// In en, this message translates to:
  /// **'https://example.com/skill.zip'**
  String get urlHint;

  /// No description provided for @newFolder.
  ///
  /// In en, this message translates to:
  /// **'New Folder'**
  String get newFolder;

  /// No description provided for @newFile.
  ///
  /// In en, this message translates to:
  /// **'New File'**
  String get newFile;

  /// No description provided for @folderName.
  ///
  /// In en, this message translates to:
  /// **'Folder Name'**
  String get folderName;

  /// No description provided for @fileName.
  ///
  /// In en, this message translates to:
  /// **'File Name'**
  String get fileName;

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get nameRequired;

  /// No description provided for @nameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Name cannot contain / or ..'**
  String get nameInvalid;

  /// No description provided for @createFailed.
  ///
  /// In en, this message translates to:
  /// **'Create failed: {error}'**
  String createFailed(Object error);

  /// No description provided for @fileContent.
  ///
  /// In en, this message translates to:
  /// **'File Content'**
  String get fileContent;

  /// No description provided for @saveSuccess.
  ///
  /// In en, this message translates to:
  /// **'Saved successfully'**
  String get saveSuccess;

  /// No description provided for @downloadToCurrentDir.
  ///
  /// In en, this message translates to:
  /// **'The zip will be extracted to current directory: {dir}'**
  String downloadToCurrentDir(String dir);

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @privacyPolicyDesc.
  ///
  /// In en, this message translates to:
  /// **'How Segunda Mente handles your data'**
  String get privacyPolicyDesc;

  /// No description provided for @llmAuthError.
  ///
  /// In en, this message translates to:
  /// **'API authentication failed. Please check your LLM configuration in Settings.'**
  String get llmAuthError;

  /// No description provided for @llmBadRequestError.
  ///
  /// In en, this message translates to:
  /// **'The request was rejected by the LLM provider. The input format may not be supported by the current model.'**
  String get llmBadRequestError;

  /// No description provided for @llmRateLimitError.
  ///
  /// In en, this message translates to:
  /// **'API rate limit exceeded. Please try again later.'**
  String get llmRateLimitError;

  /// No description provided for @llmServerError.
  ///
  /// In en, this message translates to:
  /// **'LLM service is temporarily unavailable. Please try again later.'**
  String get llmServerError;

  /// No description provided for @llmNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Network connection failed. Please check your internet connection.'**
  String get llmNetworkError;

  /// No description provided for @llmUnknownError.
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred while processing your content.'**
  String get llmUnknownError;

  /// No description provided for @llmErrorDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Processing Failed'**
  String get llmErrorDialogTitle;

  /// No description provided for @goToModelConfig.
  ///
  /// In en, this message translates to:
  /// **'Go to Settings'**
  String get goToModelConfig;

  /// No description provided for @speechModelDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Download Speech Model'**
  String get speechModelDownloadTitle;

  /// No description provided for @speechModelDownloadDesc.
  ///
  /// In en, this message translates to:
  /// **'A one-time model download (~{sizeMB}MB) is required.\n\nOnce downloaded, transcription runs entirely on-device.'**
  String speechModelDownloadDesc(Object sizeMB);

  /// No description provided for @speechModelStartDownload.
  ///
  /// In en, this message translates to:
  /// **'Start Download'**
  String get speechModelStartDownload;

  /// No description provided for @speechModelDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading model...'**
  String get speechModelDownloading;

  /// No description provided for @speechModelConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting...'**
  String get speechModelConnecting;

  /// No description provided for @speechModelExtracting.
  ///
  /// In en, this message translates to:
  /// **'Extracting model...'**
  String get speechModelExtracting;

  /// No description provided for @speechModelDownloadProgressMb.
  ///
  /// In en, this message translates to:
  /// **'{downloadedMB} / {totalMB} MB'**
  String speechModelDownloadProgressMb(Object downloadedMB, Object totalMB);

  /// No description provided for @speechModelDownloadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get speechModelDownloadErrorTitle;

  /// No description provided for @speechModelDownloadNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Could not download the speech model. Check your internet connection and try again, or switch to cloud transcription in Settings.'**
  String get speechModelDownloadNetworkError;

  /// No description provided for @speechModelDownloadCorruptError.
  ///
  /// In en, this message translates to:
  /// **'The downloaded speech model file was incomplete or corrupted. Try downloading again, or switch to cloud transcription in Settings.'**
  String get speechModelDownloadCorruptError;

  /// No description provided for @speechModelDownloadGenericError.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the speech model right now. Try again or switch to cloud transcription in Settings.'**
  String get speechModelDownloadGenericError;

  /// No description provided for @voiceRecordingStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start voice recording. Please try again.'**
  String get voiceRecordingStartFailed;

  /// No description provided for @speechModelMissingHint.
  ///
  /// In en, this message translates to:
  /// **'The on-device speech model is not downloaded. Download it in Settings > On-device transcription, or turn that option off to transcribe with ChatGPT.'**
  String get speechModelMissingHint;

  /// No description provided for @speechModelReady.
  ///
  /// In en, this message translates to:
  /// **'Speech model downloaded and ready.'**
  String get speechModelReady;

  /// No description provided for @speechModelMissing.
  ///
  /// In en, this message translates to:
  /// **'Speech model not downloaded. Without it, the microphone cannot transcribe.'**
  String get speechModelMissing;

  /// No description provided for @speechModelDownloadButton.
  ///
  /// In en, this message translates to:
  /// **'Download model (~{sizeMB} MB)'**
  String speechModelDownloadButton(Object sizeMB);

  /// No description provided for @deleteSpeechModel.
  ///
  /// In en, this message translates to:
  /// **'Delete speech model'**
  String get deleteSpeechModel;

  /// No description provided for @confirmDeleteSpeechModelMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete the downloaded local speech recognition model files? They will be downloaded again the next time local speech-to-text is used.'**
  String get confirmDeleteSpeechModelMessage;

  /// No description provided for @speechModelDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Speech model files deleted'**
  String get speechModelDeletedSuccess;

  /// No description provided for @speechModelNotDownloaded.
  ///
  /// In en, this message translates to:
  /// **'No downloaded speech model files found'**
  String get speechModelNotDownloaded;

  /// No description provided for @speechModelDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete speech model files: {error}'**
  String speechModelDeleteFailed(Object error);

  /// No description provided for @speechModelDeleteError.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the speech model. Please try again.'**
  String get speechModelDeleteError;

  /// No description provided for @speechTranscribing.
  ///
  /// In en, this message translates to:
  /// **'Recognizing...'**
  String get speechTranscribing;

  /// No description provided for @speechNoResult.
  ///
  /// In en, this message translates to:
  /// **'No speech detected'**
  String get speechNoResult;

  /// No description provided for @useLocalSpeechToTextTitle.
  ///
  /// In en, this message translates to:
  /// **'On-device transcription'**
  String get useLocalSpeechToTextTitle;

  /// No description provided for @chatBubbleTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat bubble'**
  String get chatBubbleTitle;

  /// No description provided for @chatBubbleDescription.
  ///
  /// In en, this message translates to:
  /// **'Keep a floating shortcut to chat over other apps.'**
  String get chatBubbleDescription;

  /// No description provided for @chatBubblePosted.
  ///
  /// In en, this message translates to:
  /// **'If the bubble is still hidden, tap the bubble icon on the notification or allow bubbles in Android settings.'**
  String get chatBubblePosted;

  /// No description provided for @chatBubbleNotifications.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications to turn on the bubble.'**
  String get chatBubbleNotifications;

  /// No description provided for @chatBubbleOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Android settings'**
  String get chatBubbleOpenSettings;

  /// No description provided for @chatBubbleError.
  ///
  /// In en, this message translates to:
  /// **'Could not change the chat bubble. Try again.'**
  String get chatBubbleError;

  /// No description provided for @useLocalSpeechToTextDesc.
  ///
  /// In en, this message translates to:
  /// **'On: Whisper turbo transcribes Portuguese on your device without sending audio. Download the model below. Off: audio goes straight to ChatGPT (or your configured cloud model).'**
  String get useLocalSpeechToTextDesc;

  /// No description provided for @pendingAiProcessingHint.
  ///
  /// In en, this message translates to:
  /// **'Set up AI model to process'**
  String get pendingAiProcessingHint;

  /// No description provided for @demoWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Segunda Mente!\nSee three ways to record, organize, and find your moments again.'**
  String get demoWelcome;

  /// No description provided for @demoTapAdd.
  ///
  /// In en, this message translates to:
  /// **'Tap here to create your first record'**
  String get demoTapAdd;

  /// No description provided for @demoTapSend.
  ///
  /// In en, this message translates to:
  /// **'Tap to send your first record'**
  String get demoTapSend;

  /// No description provided for @demoTapCard.
  ///
  /// In en, this message translates to:
  /// **'Tap to see how AI organized your record'**
  String get demoTapCard;

  /// No description provided for @demoDetailHint.
  ///
  /// In en, this message translates to:
  /// **'This is your AI-organized record detail. Scroll around, then go back to continue the tour.'**
  String get demoDetailHint;

  /// No description provided for @demoTapInsight.
  ///
  /// In en, this message translates to:
  /// **'Tap to see AI-generated insights'**
  String get demoTapInsight;

  /// No description provided for @demoTapKnowledge.
  ///
  /// In en, this message translates to:
  /// **'Check your auto-organized knowledge files'**
  String get demoTapKnowledge;

  /// No description provided for @demoDone.
  ///
  /// In en, this message translates to:
  /// **'Start recording your life.'**
  String get demoDone;

  /// No description provided for @demoStartTour.
  ///
  /// In en, this message translates to:
  /// **'Start tour'**
  String get demoStartTour;

  /// No description provided for @demoGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get demoGetStarted;

  /// No description provided for @demoSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get demoSkip;

  /// No description provided for @demoPrefillText.
  ///
  /// In en, this message translates to:
  /// **'Hello Segunda Mente! This is my first record 🎉'**
  String get demoPrefillText;

  /// No description provided for @visionBadge.
  ///
  /// In en, this message translates to:
  /// **'Vision'**
  String get visionBadge;

  /// No description provided for @notMultimodalHint.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente relies on multimodal model capabilities for media analysis. If your records contain images, please make sure the model you configured supports image input.'**
  String get notMultimodalHint;

  /// No description provided for @defaultModelPrefix.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultModelPrefix;

  /// No description provided for @recommendedBadge.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get recommendedBadge;

  /// No description provided for @readOnlyBadge.
  ///
  /// In en, this message translates to:
  /// **'CHAT'**
  String get readOnlyBadge;

  /// No description provided for @switchCompanion.
  ///
  /// In en, this message translates to:
  /// **'Switch companion'**
  String get switchCompanion;

  /// No description provided for @personaChatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message...'**
  String get personaChatInputHint;

  /// No description provided for @personaChatWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready to talk?'**
  String get personaChatWelcomeTitle;

  /// No description provided for @personaChatWelcomeHint.
  ///
  /// In en, this message translates to:
  /// **'Write a message to get started.'**
  String get personaChatWelcomeHint;

  /// No description provided for @personaChatThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking...'**
  String get personaChatThinking;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @showInsightTextTitle.
  ///
  /// In en, this message translates to:
  /// **'Show Segunda Mente insight comment'**
  String get showInsightTextTitle;

  /// No description provided for @showInsightTextDesc.
  ///
  /// In en, this message translates to:
  /// **'Whether to show the Segunda Mente insight as a pinned comment in the card detail comment section.'**
  String get showInsightTextDesc;

  /// No description provided for @enableCharacterCommentTitle.
  ///
  /// In en, this message translates to:
  /// **'Character auto-comment'**
  String get enableCharacterCommentTitle;

  /// No description provided for @enableCharacterCommentDesc.
  ///
  /// In en, this message translates to:
  /// **'Characters automatically comment on new records.'**
  String get enableCharacterCommentDesc;

  /// No description provided for @maxCommentCharactersTitle.
  ///
  /// In en, this message translates to:
  /// **'Max commenting characters'**
  String get maxCommentCharactersTitle;

  /// No description provided for @maxCommentCharactersDesc.
  ///
  /// In en, this message translates to:
  /// **'How many characters can participate in the live group discussion on each record. Defaults to up to 15 relevant voices.'**
  String get maxCommentCharactersDesc;

  /// No description provided for @replyTo.
  ///
  /// In en, this message translates to:
  /// **'Reply to {name}'**
  String replyTo(String name);

  /// No description provided for @cdnSignalsComments.
  ///
  /// In en, this message translates to:
  /// **'New reply received'**
  String get cdnSignalsComments;

  /// No description provided for @cdnSignalsInsight.
  ///
  /// In en, this message translates to:
  /// **'New insight generated'**
  String get cdnSignalsInsight;

  /// No description provided for @cdnSignalsBoth.
  ///
  /// In en, this message translates to:
  /// **'New reply and insight'**
  String get cdnSignalsBoth;

  /// No description provided for @untitledCard.
  ///
  /// In en, this message translates to:
  /// **'Untitled card'**
  String get untitledCard;

  /// No description provided for @locationContextTitle.
  ///
  /// In en, this message translates to:
  /// **'Location Context'**
  String get locationContextTitle;

  /// No description provided for @locationContextDescription.
  ///
  /// In en, this message translates to:
  /// **'Current city and neighborhood context for agent chat'**
  String get locationContextDescription;

  /// No description provided for @locationContextAttachTitle.
  ///
  /// In en, this message translates to:
  /// **'Attach current location to chat'**
  String get locationContextAttachTitle;

  /// No description provided for @locationContextAttachDesc.
  ///
  /// In en, this message translates to:
  /// **'Uses device GPS and reverse geocoding to provide city, district, and neighborhood context to the agent.'**
  String get locationContextAttachDesc;

  /// No description provided for @reverseGeocodingProvider.
  ///
  /// In en, this message translates to:
  /// **'Reverse geocoding provider'**
  String get reverseGeocodingProvider;

  /// No description provided for @contextGranularity.
  ///
  /// In en, this message translates to:
  /// **'Context granularity'**
  String get contextGranularity;

  /// No description provided for @granularityCity.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get granularityCity;

  /// No description provided for @granularityDistrict.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get granularityDistrict;

  /// No description provided for @granularityNeighborhood.
  ///
  /// In en, this message translates to:
  /// **'Neighborhood'**
  String get granularityNeighborhood;

  /// No description provided for @granularityStreet.
  ///
  /// In en, this message translates to:
  /// **'Street'**
  String get granularityStreet;

  /// No description provided for @granularityFullAddress.
  ///
  /// In en, this message translates to:
  /// **'Full address candidate'**
  String get granularityFullAddress;

  /// No description provided for @locationFreshness.
  ///
  /// In en, this message translates to:
  /// **'Location freshness'**
  String get locationFreshness;

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String minutesShort(int minutes);

  /// No description provided for @oneHour.
  ///
  /// In en, this message translates to:
  /// **'1 hour'**
  String get oneHour;

  /// No description provided for @testCurrentLocation.
  ///
  /// In en, this message translates to:
  /// **'Test current location'**
  String get testCurrentLocation;

  /// No description provided for @locationTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String locationTestFailed(String error);

  /// No description provided for @locationDebugGps.
  ///
  /// In en, this message translates to:
  /// **'GPS'**
  String get locationDebugGps;

  /// No description provided for @locationDebugReverseGeocode.
  ///
  /// In en, this message translates to:
  /// **'Reverse geocode'**
  String get locationDebugReverseGeocode;

  /// No description provided for @locationDebugProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get locationDebugProvider;

  /// No description provided for @locationDebugAgentContext.
  ///
  /// In en, this message translates to:
  /// **'Agent context'**
  String get locationDebugAgentContext;

  /// No description provided for @locationDebugSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get locationDebugSource;

  /// No description provided for @locationDebugAddressSummary.
  ///
  /// In en, this message translates to:
  /// **'Address summary'**
  String get locationDebugAddressSummary;

  /// No description provided for @locationDebugFullAddress.
  ///
  /// In en, this message translates to:
  /// **'Full address'**
  String get locationDebugFullAddress;

  /// No description provided for @locationDebugCoordinates.
  ///
  /// In en, this message translates to:
  /// **'Coordinates'**
  String get locationDebugCoordinates;

  /// No description provided for @locationDebugAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get locationDebugAccuracy;

  /// No description provided for @locationDebugReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get locationDebugReason;

  /// No description provided for @locationDebugOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get locationDebugOk;

  /// No description provided for @locationDebugUnavailable.
  ///
  /// In en, this message translates to:
  /// **'unavailable'**
  String get locationDebugUnavailable;

  /// No description provided for @locationDebugInjected.
  ///
  /// In en, this message translates to:
  /// **'injected'**
  String get locationDebugInjected;

  /// No description provided for @locationDebugNotInjected.
  ///
  /// In en, this message translates to:
  /// **'not injected'**
  String get locationDebugNotInjected;

  /// No description provided for @locationStatusUpdatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get locationStatusUpdatedAt;

  /// No description provided for @locationStatusSuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Current location is ready'**
  String get locationStatusSuccessTitle;

  /// No description provided for @locationStatusSuccessBody.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente can attach this location summary when location context is relevant.'**
  String get locationStatusSuccessBody;

  /// No description provided for @locationStatusApproximateTitle.
  ///
  /// In en, this message translates to:
  /// **'Approximate location only'**
  String get locationStatusApproximateTitle;

  /// No description provided for @locationStatusApproximateBody.
  ///
  /// In en, this message translates to:
  /// **'Accuracy looks city or area level. You can keep using it, or enable Precise Location in system settings for a tighter context.'**
  String get locationStatusApproximateBody;

  /// No description provided for @locationStatusServiceDisabledTitle.
  ///
  /// In en, this message translates to:
  /// **'System location is off'**
  String get locationStatusServiceDisabledTitle;

  /// No description provided for @locationStatusServiceDisabledBody.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente only uses device GPS and will not infer location from network or IP. On Android, open Location settings; on iOS, enable Settings > Privacy & Security > Location Services.'**
  String get locationStatusServiceDisabledBody;

  /// No description provided for @locationStatusPermissionDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Location permission is needed'**
  String get locationStatusPermissionDeniedTitle;

  /// No description provided for @locationStatusPermissionDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'Allow Segunda Mente to use location while testing or when location context is needed. Always access is not requested.'**
  String get locationStatusPermissionDeniedBody;

  /// No description provided for @locationStatusPermissionForeverTitle.
  ///
  /// In en, this message translates to:
  /// **'Location permission is blocked'**
  String get locationStatusPermissionForeverTitle;

  /// No description provided for @locationStatusPermissionForeverBody.
  ///
  /// In en, this message translates to:
  /// **'Open app settings and allow location for Segunda Mente. On iOS, While Using the App is enough.'**
  String get locationStatusPermissionForeverBody;

  /// No description provided for @locationStatusDisabledTitle.
  ///
  /// In en, this message translates to:
  /// **'Location Context is off'**
  String get locationStatusDisabledTitle;

  /// No description provided for @locationStatusDisabledBody.
  ///
  /// In en, this message translates to:
  /// **'Turn on the switch above and save when you want Segunda Mente to attach device location to agent context.'**
  String get locationStatusDisabledBody;

  /// No description provided for @locationStatusGeocodeUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'GPS works, address lookup failed'**
  String get locationStatusGeocodeUnavailableTitle;

  /// No description provided for @locationStatusGeocodeUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente has coordinates but will not inject GPS-only context into the agent. Check the reverse geocoding provider and try again.'**
  String get locationStatusGeocodeUnavailableBody;

  /// No description provided for @locationStatusUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Location unavailable'**
  String get locationStatusUnavailableTitle;

  /// No description provided for @locationStatusUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'Check system location services and app permission, then test again.'**
  String get locationStatusUnavailableBody;

  /// No description provided for @allowLocationPermissionButton.
  ///
  /// In en, this message translates to:
  /// **'Allow location permission'**
  String get allowLocationPermissionButton;

  /// No description provided for @openAppSettingsButton.
  ///
  /// In en, this message translates to:
  /// **'Open app settings'**
  String get openAppSettingsButton;

  /// No description provided for @openLocationSettingsButton.
  ///
  /// In en, this message translates to:
  /// **'Open location settings'**
  String get openLocationSettingsButton;

  /// No description provided for @locationSettingsOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open system settings.'**
  String get locationSettingsOpenFailed;

  /// No description provided for @locationActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Location action failed: {error}'**
  String locationActionFailed(String error);

  /// No description provided for @settingsSearchPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search settings...'**
  String get settingsSearchPlaceholder;

  /// No description provided for @settingsSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching settings found'**
  String get settingsSearchEmpty;

  /// No description provided for @importCharacterCard.
  ///
  /// In en, this message translates to:
  /// **'Import Character Card'**
  String get importCharacterCard;

  /// No description provided for @firstMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'First Message'**
  String get firstMessageLabel;

  /// No description provided for @firstMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Greeting sent on first conversation (optional)'**
  String get firstMessageHint;

  /// No description provided for @systemPromptOverrideLabel.
  ///
  /// In en, this message translates to:
  /// **'System Prompt Override'**
  String get systemPromptOverrideLabel;

  /// No description provided for @systemPromptOverrideHint.
  ///
  /// In en, this message translates to:
  /// **'Override default system prompt (advanced, optional)'**
  String get systemPromptOverrideHint;

  /// No description provided for @postHistoryInstructionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Post-History Instructions'**
  String get postHistoryInstructionsLabel;

  /// No description provided for @postHistoryInstructionsHint.
  ///
  /// In en, this message translates to:
  /// **'Instructions injected after chat history, before reply (optional)'**
  String get postHistoryInstructionsHint;

  /// No description provided for @mesExampleLabel.
  ///
  /// In en, this message translates to:
  /// **'Message Examples'**
  String get mesExampleLabel;

  /// No description provided for @mesExampleHint.
  ///
  /// In en, this message translates to:
  /// **'Example dialogues showing character style (optional)'**
  String get mesExampleHint;

  /// No description provided for @worldBookTitle.
  ///
  /// In en, this message translates to:
  /// **'World Book'**
  String get worldBookTitle;

  /// No description provided for @worldBookSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Background knowledge injected when keywords are triggered'**
  String get worldBookSubtitle;

  /// No description provided for @characterMemoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Character Memory'**
  String get characterMemoryTitle;

  /// No description provided for @characterMemorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Relationship dynamics and interaction memories between character and user'**
  String get characterMemorySubtitle;

  /// No description provided for @addTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addTooltip;

  /// No description provided for @constantBadge.
  ///
  /// In en, this message translates to:
  /// **'Constant'**
  String get constantBadge;

  /// No description provided for @worldEntryFallbackName.
  ///
  /// In en, this message translates to:
  /// **'Entry {index}'**
  String worldEntryFallbackName(Object index);

  /// No description provided for @keywordsPrefix.
  ///
  /// In en, this message translates to:
  /// **'Keywords: {keys}'**
  String keywordsPrefix(Object keys);

  /// No description provided for @memoryFallbackName.
  ///
  /// In en, this message translates to:
  /// **'Memory {index}'**
  String memoryFallbackName(Object index);

  /// No description provided for @addWorldEntry.
  ///
  /// In en, this message translates to:
  /// **'Add World Book Entry'**
  String get addWorldEntry;

  /// No description provided for @editWorldEntry.
  ///
  /// In en, this message translates to:
  /// **'Edit World Book Entry'**
  String get editWorldEntry;

  /// No description provided for @commentTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Comment / Title'**
  String get commentTitleLabel;

  /// No description provided for @entryDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Entry description (optional)'**
  String get entryDescriptionHint;

  /// No description provided for @triggerKeywordsLabel.
  ///
  /// In en, this message translates to:
  /// **'Trigger Keywords'**
  String get triggerKeywordsLabel;

  /// No description provided for @triggerKeywordsHint.
  ///
  /// In en, this message translates to:
  /// **'Comma-separated, e.g.: magic, spell'**
  String get triggerKeywordsHint;

  /// No description provided for @contentLabel.
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get contentLabel;

  /// No description provided for @worldEntryContentHint.
  ///
  /// In en, this message translates to:
  /// **'Background knowledge injected when keywords trigger'**
  String get worldEntryContentHint;

  /// No description provided for @enabledCheckbox.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabledCheckbox;

  /// No description provided for @addMemory.
  ///
  /// In en, this message translates to:
  /// **'Add Memory'**
  String get addMemory;

  /// No description provided for @editMemory.
  ///
  /// In en, this message translates to:
  /// **'Edit Memory'**
  String get editMemory;

  /// No description provided for @memoryLabelField.
  ///
  /// In en, this message translates to:
  /// **'Label'**
  String get memoryLabelField;

  /// No description provided for @memoryLabelHint.
  ///
  /// In en, this message translates to:
  /// **'Unique identifier, e.g.: name preference'**
  String get memoryLabelHint;

  /// No description provided for @memoryContentHint.
  ///
  /// In en, this message translates to:
  /// **'Memory content'**
  String get memoryContentHint;

  /// No description provided for @salienceLabel.
  ///
  /// In en, this message translates to:
  /// **'Salience: '**
  String get salienceLabel;

  /// No description provided for @labelCannotBeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Label cannot be empty'**
  String get labelCannotBeEmpty;

  /// No description provided for @importSuccess.
  ///
  /// In en, this message translates to:
  /// **'{name} imported successfully'**
  String importSuccess(Object name);

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String importFailed(Object error);

  /// No description provided for @supportedFormats.
  ///
  /// In en, this message translates to:
  /// **'Supported Formats'**
  String get supportedFormats;

  /// No description provided for @tavernImportDescription.
  ///
  /// In en, this message translates to:
  /// **'• SillyTavern V2 character cards (.json)\n• PNG images with embedded cards (.png)\n\nFields like persona, world book, etc. will be automatically mapped to Segunda Mente character format.'**
  String get tavernImportDescription;

  /// No description provided for @pickCharacterFile.
  ///
  /// In en, this message translates to:
  /// **'Pick Character File'**
  String get pickCharacterFile;

  /// No description provided for @repickFile.
  ///
  /// In en, this message translates to:
  /// **'Pick Another File'**
  String get repickFile;

  /// No description provided for @personaSettingSection.
  ///
  /// In en, this message translates to:
  /// **'Persona'**
  String get personaSettingSection;

  /// No description provided for @systemPromptSection.
  ///
  /// In en, this message translates to:
  /// **'System Prompt'**
  String get systemPromptSection;

  /// No description provided for @worldEntriesCount.
  ///
  /// In en, this message translates to:
  /// **'World Book: {count} entries'**
  String worldEntriesCount(Object count);

  /// No description provided for @fileLabel.
  ///
  /// In en, this message translates to:
  /// **'File: {filename}'**
  String fileLabel(Object filename);

  /// No description provided for @conflictWarning.
  ///
  /// In en, this message translates to:
  /// **'Character with same name already exists: {names}. Importing will create a new character without overwriting existing ones.'**
  String conflictWarning(Object names);

  /// No description provided for @setPrimaryCompanionTitle.
  ///
  /// In en, this message translates to:
  /// **'Set as Primary Companion'**
  String get setPrimaryCompanionTitle;

  /// No description provided for @setPrimaryCompanionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Automatically set as your primary companion after import'**
  String get setPrimaryCompanionSubtitle;

  /// No description provided for @confirmImport.
  ///
  /// In en, this message translates to:
  /// **'Confirm Import'**
  String get confirmImport;

  /// No description provided for @chatBackground.
  ///
  /// In en, this message translates to:
  /// **'Chat Background'**
  String get chatBackground;

  /// No description provided for @chooseChatBackgroundImage.
  ///
  /// In en, this message translates to:
  /// **'Choose background image'**
  String get chooseChatBackgroundImage;

  /// No description provided for @earlyUpdateSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'App updates'**
  String get earlyUpdateSettingsTitle;

  /// No description provided for @earlyUpdateSettingsDesc.
  ///
  /// In en, this message translates to:
  /// **'Check the public GitHub repository for a newer matching Android build and download its APK.'**
  String get earlyUpdateSettingsDesc;

  /// No description provided for @earlyUpdateUnsupported.
  ///
  /// In en, this message translates to:
  /// **'App updates are only available on Android Stable and Early builds.'**
  String get earlyUpdateUnsupported;

  /// No description provided for @earlyUpdateAutoCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto check for updates'**
  String get earlyUpdateAutoCheckTitle;

  /// No description provided for @earlyUpdateAutoCheckDesc.
  ///
  /// In en, this message translates to:
  /// **'Check at startup at most once every 12 hours.'**
  String get earlyUpdateAutoCheckDesc;

  /// No description provided for @earlyUpdateWifiOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Download on Wi-Fi only'**
  String get earlyUpdateWifiOnlyTitle;

  /// No description provided for @earlyUpdateWifiOnlyDesc.
  ///
  /// In en, this message translates to:
  /// **'Skip update downloads while using mobile data.'**
  String get earlyUpdateWifiOnlyDesc;

  /// No description provided for @earlyUpdateAutoInstallTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto download and install'**
  String get earlyUpdateAutoInstallTitle;

  /// No description provided for @earlyUpdateAutoInstallDesc.
  ///
  /// In en, this message translates to:
  /// **'When a new build is found, download it and open the Android installer automatically.'**
  String get earlyUpdateAutoInstallDesc;

  /// No description provided for @earlyUpdateCheckNow.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get earlyUpdateCheckNow;

  /// No description provided for @earlyUpdateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking GitHub releases...'**
  String get earlyUpdateChecking;

  /// No description provided for @earlyUpdateSkippedMobile.
  ///
  /// In en, this message translates to:
  /// **'Skipped because Wi-Fi-only downloads are enabled.'**
  String get earlyUpdateSkippedMobile;

  /// No description provided for @earlyUpdateNoUpdate.
  ///
  /// In en, this message translates to:
  /// **'You already have the latest supported build.'**
  String get earlyUpdateNoUpdate;

  /// No description provided for @earlyUpdateFound.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available.'**
  String earlyUpdateFound(Object version);

  /// No description provided for @earlyUpdateDownloadAndInstall.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get earlyUpdateDownloadAndInstall;

  /// No description provided for @earlyUpdateDownloadInProgress.
  ///
  /// In en, this message translates to:
  /// **'Downloading update...'**
  String get earlyUpdateDownloadInProgress;

  /// No description provided for @earlyUpdateDownloadingPercent.
  ///
  /// In en, this message translates to:
  /// **'Downloading update: {percent}%'**
  String earlyUpdateDownloadingPercent(Object percent);

  /// No description provided for @earlyUpdateDownloadReadyToInstall.
  ///
  /// In en, this message translates to:
  /// **'Update package downloaded. Ready to install.'**
  String get earlyUpdateDownloadReadyToInstall;

  /// No description provided for @earlyUpdateInstallDownloadedPackage.
  ///
  /// In en, this message translates to:
  /// **'Install downloaded package'**
  String get earlyUpdateInstallDownloadedPackage;

  /// No description provided for @earlyUpdateClearDownloadedPackage.
  ///
  /// In en, this message translates to:
  /// **'Clear downloaded package'**
  String get earlyUpdateClearDownloadedPackage;

  /// No description provided for @earlyUpdateClearDownloadedPackageSuccess.
  ///
  /// In en, this message translates to:
  /// **'Downloaded update package cleared.'**
  String get earlyUpdateClearDownloadedPackageSuccess;

  /// No description provided for @earlyUpdateInstallStarted.
  ///
  /// In en, this message translates to:
  /// **'Android installer opened.'**
  String get earlyUpdateInstallStarted;

  /// No description provided for @earlyUpdateInstallPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Allow Segunda Mente to install unknown apps, then tap download and install again.'**
  String get earlyUpdateInstallPermissionRequired;

  /// No description provided for @earlyUpdateLastChecked.
  ///
  /// In en, this message translates to:
  /// **'Last checked: {time}'**
  String earlyUpdateLastChecked(Object time);

  /// No description provided for @earlyUpdateCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Update check failed: {error}'**
  String earlyUpdateCheckFailed(Object error);

  /// No description provided for @earlyUpdateDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'App update available'**
  String get earlyUpdateDialogTitle;

  /// No description provided for @earlyUpdateReleaseNotes.
  ///
  /// In en, this message translates to:
  /// **'Release notes'**
  String get earlyUpdateReleaseNotes;

  /// No description provided for @dismissAllNotifications.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get dismissAllNotifications;

  /// No description provided for @dismissByType.
  ///
  /// In en, this message translates to:
  /// **'Clear by type'**
  String get dismissByType;

  /// No description provided for @dismissTypeSystemAction.
  ///
  /// In en, this message translates to:
  /// **'Reminders & events'**
  String get dismissTypeSystemAction;

  /// No description provided for @dismissTypeClarification.
  ///
  /// In en, this message translates to:
  /// **'Clarifications'**
  String get dismissTypeClarification;

  /// No description provided for @dismissTypeCardUpdate.
  ///
  /// In en, this message translates to:
  /// **'Card updates'**
  String get dismissTypeCardUpdate;

  /// No description provided for @dismissedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} cleared'**
  String dismissedCount(Object count);

  /// No description provided for @dataImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import files'**
  String get dataImportTitle;

  /// No description provided for @dataImportSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Bring old files into Segunda Mente, then decide whether to organize them.'**
  String get dataImportSettingsDescription;

  /// No description provided for @dataImportDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose old notes, exported records, documents, or ZIP archives. Segunda Mente saves a copy first and leaves the original files untouched. After import, you can decide whether Segunda Mente should help organize them.'**
  String get dataImportDescription;

  /// No description provided for @dataImportSelectFiles.
  ///
  /// In en, this message translates to:
  /// **'Choose files to import'**
  String get dataImportSelectFiles;

  /// No description provided for @dataImportImporting.
  ///
  /// In en, this message translates to:
  /// **'Saving files...'**
  String get dataImportImporting;

  /// No description provided for @dataImportQueueing.
  ///
  /// In en, this message translates to:
  /// **'Queueing processing...'**
  String get dataImportQueueing;

  /// No description provided for @dataImportInProgressNotice.
  ///
  /// In en, this message translates to:
  /// **'Please wait until the current import or queueing operation finishes.'**
  String get dataImportInProgressNotice;

  /// No description provided for @dataImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Files saved in Segunda Mente'**
  String get dataImportSuccess;

  /// No description provided for @dataImportOnlyStored.
  ///
  /// In en, this message translates to:
  /// **'Files saved. No organization started.'**
  String get dataImportOnlyStored;

  /// No description provided for @dataImportQueued.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente will organize this import in the background.'**
  String get dataImportQueued;

  /// No description provided for @dataImportProcessTitle.
  ///
  /// In en, this message translates to:
  /// **'Organize this import?'**
  String get dataImportProcessTitle;

  /// No description provided for @dataImportProcessPrompt.
  ///
  /// In en, this message translates to:
  /// **'You imported {count} files. Choose whether Segunda Mente should organize them now, or just keep the originals.'**
  String dataImportProcessPrompt(Object count);

  /// No description provided for @dataImportProcessKnowledgeBase.
  ///
  /// In en, this message translates to:
  /// **'Organize into knowledge base'**
  String get dataImportProcessKnowledgeBase;

  /// No description provided for @dataImportProcessKnowledgeBaseDesc.
  ///
  /// In en, this message translates to:
  /// **'Best for documents, notes, project material, and references. Segunda Mente will extract useful information and group it for later use.'**
  String get dataImportProcessKnowledgeBaseDesc;

  /// No description provided for @dataImportProcessTimelineCards.
  ///
  /// In en, this message translates to:
  /// **'Create timeline records'**
  String get dataImportProcessTimelineCards;

  /// No description provided for @dataImportProcessTimelineCardsDesc.
  ///
  /// In en, this message translates to:
  /// **'Best for diaries, chat logs, activity history, and old exports. Segunda Mente will turn time-based content into records when it makes sense.'**
  String get dataImportProcessTimelineCardsDesc;

  /// No description provided for @dataImportImpactNone.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente will only keep these original files. No AI organization will start.'**
  String get dataImportImpactNone;

  /// No description provided for @dataImportImpactKnowledgeBase.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente will read these files and organize useful long-term information into the knowledge base. It will not proactively create timeline records.'**
  String get dataImportImpactKnowledgeBase;

  /// No description provided for @dataImportImpactTimelineCards.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente will read these files and create timeline records for life events or dated history when appropriate. It will not proactively organize the knowledge base.'**
  String get dataImportImpactTimelineCards;

  /// No description provided for @dataImportImpactBoth.
  ///
  /// In en, this message translates to:
  /// **'Segunda Mente will try to create timeline records and organize reusable information into the knowledge base. This is best for a complete personal archive.'**
  String get dataImportImpactBoth;

  /// No description provided for @dataImportFinish.
  ///
  /// In en, this message translates to:
  /// **'Just save them'**
  String get dataImportFinish;

  /// No description provided for @noImages.
  ///
  /// In en, this message translates to:
  /// **'No images'**
  String get noImages;

  /// No description provided for @noMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages'**
  String get noMessages;

  /// No description provided for @sketchContent.
  ///
  /// In en, this message translates to:
  /// **'Sketch content'**
  String get sketchContent;

  /// No description provided for @emptyFolder.
  ///
  /// In en, this message translates to:
  /// **'Empty folder'**
  String get emptyFolder;

  /// No description provided for @usernameAlreadyTaken.
  ///
  /// In en, this message translates to:
  /// **'Username already taken'**
  String get usernameAlreadyTaken;

  /// No description provided for @registrationFailed.
  ///
  /// In en, this message translates to:
  /// **'Registration failed'**
  String get registrationFailed;

  /// No description provided for @loginFailed.
  ///
  /// In en, this message translates to:
  /// **'Login failed'**
  String get loginFailed;

  /// No description provided for @paymentCreationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start payment'**
  String get paymentCreationFailed;

  /// No description provided for @completePayment.
  ///
  /// In en, this message translates to:
  /// **'Complete payment'**
  String get completePayment;

  /// No description provided for @commentReplyToYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get commentReplyToYou;

  /// No description provided for @commentAuthorUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get commentAuthorUser;

  /// No description provided for @commentAuthorAi.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get commentAuthorAi;

  /// No description provided for @authorizationCancelled.
  ///
  /// In en, this message translates to:
  /// **'Authorization cancelled'**
  String get authorizationCancelled;

  /// No description provided for @timelineWeekNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Week {week}'**
  String timelineWeekNumberLabel(Object week);

  /// No description provided for @timelineWeekLabel.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get timelineWeekLabel;

  /// No description provided for @eventCardDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get eventCardDefaultTitle;

  /// No description provided for @memoryNoLongTermYet.
  ///
  /// In en, this message translates to:
  /// **'No long-term memories yet.'**
  String get memoryNoLongTermYet;

  /// No description provided for @memoryNoRecentBuffer.
  ///
  /// In en, this message translates to:
  /// **'No recent memories in buffer.'**
  String get memoryNoRecentBuffer;

  /// No description provided for @memoryGeneralSubject.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get memoryGeneralSubject;

  /// No description provided for @debugging.
  ///
  /// In en, this message translates to:
  /// **'Debugging'**
  String get debugging;

  /// No description provided for @agentStates.
  ///
  /// In en, this message translates to:
  /// **'Agent States'**
  String get agentStates;

  /// No description provided for @logLevel.
  ///
  /// In en, this message translates to:
  /// **'Level: '**
  String get logLevel;

  /// No description provided for @taskIdLabel.
  ///
  /// In en, this message translates to:
  /// **'ID: {id}'**
  String taskIdLabel(Object id);

  /// No description provided for @taskBizIdLabel.
  ///
  /// In en, this message translates to:
  /// **'BizID: {bizId}'**
  String taskBizIdLabel(Object bizId);

  /// No description provided for @taskStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status: {status}'**
  String taskStatusLabel(Object status);

  /// No description provided for @taskScheduledLabel.
  ///
  /// In en, this message translates to:
  /// **'Scheduled: {date}'**
  String taskScheduledLabel(Object date);

  /// No description provided for @taskCompletedLabel.
  ///
  /// In en, this message translates to:
  /// **'Completed: {date}'**
  String taskCompletedLabel(Object date);

  /// No description provided for @oauthCouldNotLaunchBrowser.
  ///
  /// In en, this message translates to:
  /// **'Could not launch browser for OAuth'**
  String get oauthCouldNotLaunchBrowser;

  /// No description provided for @authorizationTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Authorization timed out'**
  String get authorizationTimedOut;

  /// No description provided for @sendLeavesDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'This text leaves the phone'**
  String get sendLeavesDeviceTitle;

  /// No description provided for @noTimestampsFound.
  ///
  /// In en, this message translates to:
  /// **'No timestamps found'**
  String get noTimestampsFound;

  /// No description provided for @pdfImportUnsupported.
  ///
  /// In en, this message translates to:
  /// **'PDF is not imported'**
  String get pdfImportUnsupported;

  /// No description provided for @importTranscriptFile.
  ///
  /// In en, this message translates to:
  /// **'Import transcript'**
  String get importTranscriptFile;

  /// No description provided for @openSessionReport.
  ///
  /// In en, this message translates to:
  /// **'Open report'**
  String get openSessionReport;

  /// No description provided for @sessionReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Session report'**
  String get sessionReportTitle;

  /// No description provided for @reportKindFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get reportKindFree;

  /// No description provided for @reportKindMeeting.
  ///
  /// In en, this message translates to:
  /// **'Meeting'**
  String get reportKindMeeting;

  /// No description provided for @reportKindBrainstorm.
  ///
  /// In en, this message translates to:
  /// **'Brainstorm'**
  String get reportKindBrainstorm;

  /// No description provided for @reportKindJournal.
  ///
  /// In en, this message translates to:
  /// **'Journal'**
  String get reportKindJournal;

  /// No description provided for @reportKindStudy.
  ///
  /// In en, this message translates to:
  /// **'Study'**
  String get reportKindStudy;

  /// No description provided for @reportKindCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get reportKindCustom;

  /// No description provided for @reportCustomName.
  ///
  /// In en, this message translates to:
  /// **'Report name'**
  String get reportCustomName;

  /// No description provided for @reportGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate draft'**
  String get reportGenerate;

  /// No description provided for @reportGenerateModel.
  ///
  /// In en, this message translates to:
  /// **'Generate with the model'**
  String get reportGenerateModel;

  /// No description provided for @reportModelFallback.
  ///
  /// In en, this message translates to:
  /// **'The model did not answer validly; the local draft was used.'**
  String get reportModelFallback;

  /// No description provided for @reportModelConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This session\'s text will be sent to the configured model to organize the report. Nothing is sent without your confirmation.'**
  String get reportModelConfirmBody;

  /// No description provided for @reportConfidenceHigh.
  ///
  /// In en, this message translates to:
  /// **'High confidence: exact quote, owner and due date stated'**
  String get reportConfidenceHigh;

  /// No description provided for @reportConfidenceMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium confidence: exact quote, but owner or due date is missing'**
  String get reportConfidenceMedium;

  /// No description provided for @reportConfidenceLow.
  ///
  /// In en, this message translates to:
  /// **'Low confidence: the quote is too short to prove the item'**
  String get reportConfidenceLow;

  /// No description provided for @reportDuplicateOf.
  ///
  /// In en, this message translates to:
  /// **'Possible duplicate of {id}. Nothing was removed; you decide.'**
  String reportDuplicateOf(Object id);

  /// No description provided for @reportAmbiguousDueTitle.
  ///
  /// In en, this message translates to:
  /// **'Date is not exact'**
  String get reportAmbiguousDueTitle;

  /// No description provided for @reportAmbiguousDueBody.
  ///
  /// In en, this message translates to:
  /// **'The due date \"{due}\" is not an exact date. Confirm the task like this, or go back and edit it?'**
  String reportAmbiguousDueBody(Object due);

  /// No description provided for @reportAmbiguousDueConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm as is'**
  String get reportAmbiguousDueConfirm;

  /// No description provided for @todoTitle.
  ///
  /// In en, this message translates to:
  /// **'To-do list'**
  String get todoTitle;

  /// No description provided for @todoTabToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todoTabToday;

  /// No description provided for @todoTabUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get todoTabUpcoming;

  /// No description provided for @todoTabOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get todoTabOverdue;

  /// No description provided for @todoOverdueTabSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Overdue, {count} task} other{Overdue, {count} tasks}}'**
  String todoOverdueTabSemantics(int count);

  /// No description provided for @todoTabAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get todoTabAll;

  /// No description provided for @todoEmptyAll.
  ///
  /// In en, this message translates to:
  /// **'No tasks yet.'**
  String get todoEmptyAll;

  /// No description provided for @todoPhotoFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose photo from gallery'**
  String get todoPhotoFromGallery;

  /// No description provided for @todoPhotoFromCamera.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get todoPhotoFromCamera;

  /// No description provided for @todoPhotoOpen.
  ///
  /// In en, this message translates to:
  /// **'Open photo'**
  String get todoPhotoOpen;

  /// No description provided for @todoPhotoRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get todoPhotoRemove;

  /// No description provided for @todoPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} photo} other{{count} photos}}'**
  String todoPhotoCount(int count);

  /// No description provided for @todoPhotoSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the photo.'**
  String get todoPhotoSaveFailed;

  /// No description provided for @todoTabCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get todoTabCompleted;

  /// No description provided for @todoSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search all tasks'**
  String get todoSearchHint;

  /// No description provided for @todoSearchResultsHeader.
  ///
  /// In en, this message translates to:
  /// **'Search results'**
  String get todoSearchResultsHeader;

  /// No description provided for @todoSearchResultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{# task across all tabs} other{# tasks across all tabs}}'**
  String todoSearchResultsCount(int count);

  /// No description provided for @todoSearchStart.
  ///
  /// In en, this message translates to:
  /// **'Type to search all tasks.'**
  String get todoSearchStart;

  /// No description provided for @todoNoResults.
  ///
  /// In en, this message translates to:
  /// **'No item matches this search.'**
  String get todoNoResults;

  /// No description provided for @todoPriorityFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter by priority'**
  String get todoPriorityFilterTitle;

  /// No description provided for @todoFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All priorities'**
  String get todoFilterAll;

  /// No description provided for @todoFilterClear.
  ///
  /// In en, this message translates to:
  /// **'Clear filter'**
  String get todoFilterClear;

  /// No description provided for @todoPriorityLabel.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get todoPriorityLabel;

  /// No description provided for @todoPriorityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get todoPriorityLow;

  /// No description provided for @todoPriorityNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get todoPriorityNormal;

  /// No description provided for @todoPriorityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get todoPriorityHigh;

  /// No description provided for @todoPriorityUrgent.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get todoPriorityUrgent;

  /// No description provided for @todoStatusToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todoStatusToday;

  /// No description provided for @todoStatusUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get todoStatusUpcoming;

  /// No description provided for @todoStatusOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get todoStatusOverdue;

  /// No description provided for @todoStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get todoStatusCompleted;

  /// No description provided for @todoStatusNoDate.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get todoStatusNoDate;

  /// No description provided for @todoUndatedSection.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get todoUndatedSection;

  /// No description provided for @todoEmptyToday.
  ///
  /// In en, this message translates to:
  /// **'No tasks for today.'**
  String get todoEmptyToday;

  /// No description provided for @todoEmptyUpcoming.
  ///
  /// In en, this message translates to:
  /// **'No upcoming tasks.'**
  String get todoEmptyUpcoming;

  /// No description provided for @todoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load tasks.'**
  String get todoLoadFailed;

  /// No description provided for @todoDeleted.
  ///
  /// In en, this message translates to:
  /// **'Task deleted'**
  String get todoDeleted;

  /// No description provided for @todoUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get todoUndo;

  /// No description provided for @cardTasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Tasks in this record'**
  String get cardTasksTitle;

  /// No description provided for @cardTasksNoDate.
  ///
  /// In en, this message translates to:
  /// **'no date'**
  String get cardTasksNoDate;

  /// No description provided for @cardTasksAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add {count} to Todo'**
  String cardTasksAddButton(int count);

  /// No description provided for @cardTasksCheckOne.
  ///
  /// In en, this message translates to:
  /// **'Check a task'**
  String get cardTasksCheckOne;

  /// No description provided for @cardTasksNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get cardTasksNotNow;

  /// No description provided for @cardTasksInTodo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 task in Todo} other{{count} tasks in Todo}}'**
  String cardTasksInTodo(int count);

  /// No description provided for @cardTasksOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get cardTasksOpen;

  /// No description provided for @cardTasksAdded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 task added} other{{count} tasks added}}'**
  String cardTasksAdded(int count);

  /// No description provided for @todoSeriesActive.
  ///
  /// In en, this message translates to:
  /// **'Series active'**
  String get todoSeriesActive;

  /// No description provided for @todoSeriesNext.
  ///
  /// In en, this message translates to:
  /// **'Next: {date}'**
  String todoSeriesNext(Object date);

  /// No description provided for @todoTaskActions.
  ///
  /// In en, this message translates to:
  /// **'Task actions'**
  String get todoTaskActions;

  /// No description provided for @todoSubtasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Subtasks'**
  String get todoSubtasksTitle;

  /// No description provided for @todoSubtaskHint.
  ///
  /// In en, this message translates to:
  /// **'New subtask'**
  String get todoSubtaskHint;

  /// No description provided for @todoSubtaskAdd.
  ///
  /// In en, this message translates to:
  /// **'Add subtask'**
  String get todoSubtaskAdd;

  /// No description provided for @todoSubtaskRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove subtask'**
  String get todoSubtaskRemove;

  /// No description provided for @todoMarkDone.
  ///
  /// In en, this message translates to:
  /// **'Complete task'**
  String get todoMarkDone;

  /// No description provided for @todoReopenTask.
  ///
  /// In en, this message translates to:
  /// **'Reopen task'**
  String get todoReopenTask;

  /// No description provided for @todoAdd.
  ///
  /// In en, this message translates to:
  /// **'Add task'**
  String get todoAdd;

  /// No description provided for @todoEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit task'**
  String get todoEdit;

  /// No description provided for @todoTextHint.
  ///
  /// In en, this message translates to:
  /// **'What needs to be done'**
  String get todoTextHint;

  /// No description provided for @todoSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get todoSave;

  /// No description provided for @todoProposalHeading.
  ///
  /// In en, this message translates to:
  /// **'Task suggestion'**
  String get todoProposalHeading;

  /// No description provided for @todoProposalReview.
  ///
  /// In en, this message translates to:
  /// **'Review and add'**
  String get todoProposalReview;

  /// No description provided for @todoProposalReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review task suggestion'**
  String get todoProposalReviewTitle;

  /// No description provided for @todoProposalConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm and add'**
  String get todoProposalConfirm;

  /// No description provided for @todoProposalDateUnclear.
  ///
  /// In en, this message translates to:
  /// **'The AI could not resolve this date.'**
  String get todoProposalDateUnclear;

  /// No description provided for @todoProposalTimeUnclear.
  ///
  /// In en, this message translates to:
  /// **'The AI could not resolve this time.'**
  String get todoProposalTimeUnclear;

  /// No description provided for @todoProposalUseNoDate.
  ///
  /// In en, this message translates to:
  /// **'Keep without a date'**
  String get todoProposalUseNoDate;

  /// No description provided for @todoProposalUseNoTime.
  ///
  /// In en, this message translates to:
  /// **'Keep without a time'**
  String get todoProposalUseNoTime;

  /// No description provided for @todoProposalDateMustResolve.
  ///
  /// In en, this message translates to:
  /// **'Choose a date or confirm that the task will have no date.'**
  String get todoProposalDateMustResolve;

  /// No description provided for @todoProposalTimeMustResolve.
  ///
  /// In en, this message translates to:
  /// **'Choose a time or confirm that the task will have no time.'**
  String get todoProposalTimeMustResolve;

  /// No description provided for @todoProposalNoDate.
  ///
  /// In en, this message translates to:
  /// **'No date set'**
  String get todoProposalNoDate;

  /// No description provided for @todoProposalAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to Todo.'**
  String get todoProposalAdded;

  /// No description provided for @todoProposalDeleted.
  ///
  /// In en, this message translates to:
  /// **'This proposal already created a task that was deleted.'**
  String get todoProposalDeleted;

  /// No description provided for @todoProposalSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not add the task. Try again.'**
  String get todoProposalSaveFailed;

  /// No description provided for @todoProposalAlertHint.
  ///
  /// In en, this message translates to:
  /// **'Default alert: {minutes} min before'**
  String todoProposalAlertHint(int minutes);

  /// No description provided for @todoAlarmChannelName.
  ///
  /// In en, this message translates to:
  /// **'Task reminders'**
  String get todoAlarmChannelName;

  /// No description provided for @todoAlarmChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Time-sensitive reminders for your Todo tasks.'**
  String get todoAlarmChannelDescription;

  /// No description provided for @todoAlarmNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Task reminder'**
  String get todoAlarmNotificationTitle;

  /// No description provided for @todoAlarmNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'{task} · due at {time}'**
  String todoAlarmNotificationBody(String task, String time);

  /// No description provided for @todoAlarmSnoozeAction.
  ///
  /// In en, this message translates to:
  /// **'Snooze 10 min'**
  String get todoAlarmSnoozeAction;

  /// No description provided for @todoAlarmCompleteAction.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get todoAlarmCompleteAction;

  /// No description provided for @todoAlarmOpenAction.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get todoAlarmOpenAction;

  /// No description provided for @todoAlarmNotificationsDenied.
  ///
  /// In en, this message translates to:
  /// **'Task notifications are off. Turn them on to receive reminders.'**
  String get todoAlarmNotificationsDenied;

  /// No description provided for @todoAlarmExactDenied.
  ///
  /// In en, this message translates to:
  /// **'Exact alarms are off. Task reminders are not guaranteed.'**
  String get todoAlarmExactDenied;

  /// No description provided for @todoAlarmBothDenied.
  ///
  /// In en, this message translates to:
  /// **'Notifications and exact alarms are off. Task reminders are not guaranteed.'**
  String get todoAlarmBothDenied;

  /// No description provided for @todoAlarmUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Task alarm permissions could not be checked. Reminders are not guaranteed.'**
  String get todoAlarmUnavailable;

  /// No description provided for @todoAlarmConfigure.
  ///
  /// In en, this message translates to:
  /// **'Configure'**
  String get todoAlarmConfigure;

  /// No description provided for @todoLegacyFileDamaged.
  ///
  /// In en, this message translates to:
  /// **'The old task file was damaged and was kept as {fileName}.'**
  String todoLegacyFileDamaged(String fileName);

  /// No description provided for @todoOpenSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get todoOpenSource;

  /// No description provided for @todoSourceChanged.
  ///
  /// In en, this message translates to:
  /// **'The report changed; check the source before relying on this copy.'**
  String get todoSourceChanged;

  /// No description provided for @todoAddFromReport.
  ///
  /// In en, this message translates to:
  /// **'Add to to-do list'**
  String get todoAddFromReport;

  /// No description provided for @todoAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to the to-do list'**
  String get todoAdded;

  /// No description provided for @exportSavedTo.
  ///
  /// In en, this message translates to:
  /// **'Saved to {path}'**
  String exportSavedTo(String path);

  /// No description provided for @documentCitationYou.
  ///
  /// In en, this message translates to:
  /// **'your comment'**
  String get documentCitationYou;

  /// No description provided for @documentCitationFrom.
  ///
  /// In en, this message translates to:
  /// **'comment by {name}'**
  String documentCitationFrom(String name);

  /// No description provided for @reportUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Unconfirmed'**
  String get reportUnconfirmed;

  /// No description provided for @reportApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get reportApproved;

  /// No description provided for @reportDiscarded.
  ///
  /// In en, this message translates to:
  /// **'Discarded'**
  String get reportDiscarded;

  /// No description provided for @reportApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get reportApprove;

  /// No description provided for @reportDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get reportDiscard;

  /// No description provided for @reportEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get reportEdit;

  /// No description provided for @reportEditTextLabel.
  ///
  /// In en, this message translates to:
  /// **'Item text'**
  String get reportEditTextLabel;

  /// No description provided for @reportEditAssigneeLabel.
  ///
  /// In en, this message translates to:
  /// **'Assignee'**
  String get reportEditAssigneeLabel;

  /// No description provided for @reportEditDueLabel.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get reportEditDueLabel;

  /// No description provided for @reportEditReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Reason for change (optional)'**
  String get reportEditReasonHint;

  /// No description provided for @reportRevisionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Revision history'**
  String get reportRevisionsTitle;

  /// No description provided for @reportRevisionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No revisions recorded for this session'**
  String get reportRevisionsEmpty;

  /// No description provided for @reportRevisionFieldText.
  ///
  /// In en, this message translates to:
  /// **'Text modified'**
  String get reportRevisionFieldText;

  /// No description provided for @reportRevisionFieldStatus.
  ///
  /// In en, this message translates to:
  /// **'Status modified'**
  String get reportRevisionFieldStatus;

  /// No description provided for @reportRevisionReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reportRevisionReasonLabel;

  /// No description provided for @reportSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Source excerpt'**
  String get reportSourceTitle;

  /// No description provided for @reportSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search items'**
  String get reportSearchHint;

  /// No description provided for @reportDefinitiveTask.
  ///
  /// In en, this message translates to:
  /// **'Definitive task'**
  String get reportDefinitiveTask;

  /// No description provided for @reportSectionSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get reportSectionSummary;

  /// No description provided for @reportSectionIdea.
  ///
  /// In en, this message translates to:
  /// **'Ideas'**
  String get reportSectionIdea;

  /// No description provided for @reportSectionOpportunity.
  ///
  /// In en, this message translates to:
  /// **'Opportunities'**
  String get reportSectionOpportunity;

  /// No description provided for @reportSectionDecision.
  ///
  /// In en, this message translates to:
  /// **'Decisions'**
  String get reportSectionDecision;

  /// No description provided for @reportSectionTask.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get reportSectionTask;

  /// No description provided for @reportSectionFollowUp.
  ///
  /// In en, this message translates to:
  /// **'Follow-ups'**
  String get reportSectionFollowUp;

  /// No description provided for @reportSectionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Questions'**
  String get reportSectionQuestion;

  /// No description provided for @reportExportMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Markdown'**
  String get reportExportMarkdown;

  /// No description provided for @reportExportPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get reportExportPdf;

  /// No description provided for @reportExportDocx.
  ///
  /// In en, this message translates to:
  /// **'DOCX'**
  String get reportExportDocx;

  /// No description provided for @exportPdfNotTagged.
  ///
  /// In en, this message translates to:
  /// **'The PDF is not tagged for screen readers. Use DOCX or Markdown for assistive reading.'**
  String get exportPdfNotTagged;

  /// No description provided for @exportPdfDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft PDF'**
  String get exportPdfDraft;

  /// No description provided for @reportImagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Images attached by you'**
  String get reportImagesTitle;

  /// No description provided for @reportImagesDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'These images are visual references only; they do not prove report items.'**
  String get reportImagesDisclaimer;

  /// No description provided for @reportImagesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No related image is available.'**
  String get reportImagesUnavailable;

  /// No description provided for @reportImageSource.
  ///
  /// In en, this message translates to:
  /// **'Source: message {index} {timestamp}'**
  String reportImageSource(Object index, Object timestamp);

  /// No description provided for @addToCalendarFailed.
  ///
  /// In en, this message translates to:
  /// **'No calendar app could open the new event.'**
  String get addToCalendarFailed;

  /// No description provided for @addAttachment.
  ///
  /// In en, this message translates to:
  /// **'Attach'**
  String get addAttachment;

  /// No description provided for @attachGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get attachGallery;

  /// No description provided for @attachNoVisionWarning.
  ///
  /// In en, this message translates to:
  /// **'The model chosen for chat may not read images. Pick a vision model in AI models and services, or the photo will be ignored.'**
  String get attachNoVisionWarning;

  /// No description provided for @attachPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get attachPdf;

  /// No description provided for @attachAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get attachAudio;

  /// No description provided for @openSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get openSourceLicenses;

  /// No description provided for @licenseLegalese.
  ///
  /// In en, this message translates to:
  /// **'Free software under GPL-3.0. Fork of Memex (github.com/memex-lab/memex). Source: github.com/playertwo1/segundamente.'**
  String get licenseLegalese;

  /// No description provided for @navMenu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get navMenu;

  /// No description provided for @navTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get navTimeline;

  /// No description provided for @navKnowledge.
  ///
  /// In en, this message translates to:
  /// **'Knowledge'**
  String get navKnowledge;

  /// No description provided for @navToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get navToday;

  /// No description provided for @navTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get navTasks;

  /// No description provided for @navJournal.
  ///
  /// In en, this message translates to:
  /// **'Journal'**
  String get navJournal;

  /// No description provided for @navInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get navInbox;

  /// No description provided for @horizonteTodayGreeting.
  ///
  /// In en, this message translates to:
  /// **'Good to see you'**
  String get horizonteTodayGreeting;

  /// No description provided for @horizonteTodaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your calm overview for the day.'**
  String get horizonteTodaySubtitle;

  /// No description provided for @horizonteTodayShortcutsLabel.
  ///
  /// In en, this message translates to:
  /// **'QUICK ACCESS'**
  String get horizonteTodayShortcutsLabel;

  /// No description provided for @horizonteTodayOpenJournal.
  ///
  /// In en, this message translates to:
  /// **'Open journal'**
  String get horizonteTodayOpenJournal;

  /// No description provided for @horizonteTodayOpenTasks.
  ///
  /// In en, this message translates to:
  /// **'View tasks'**
  String get horizonteTodayOpenTasks;

  /// No description provided for @horizonteTodayOpenCalendar.
  ///
  /// In en, this message translates to:
  /// **'Open calendar'**
  String get horizonteTodayOpenCalendar;

  /// No description provided for @horizonteInboxFilterUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get horizonteInboxFilterUnread;

  /// No description provided for @horizonteInboxFilterPersonas.
  ///
  /// In en, this message translates to:
  /// **'Personas'**
  String get horizonteInboxFilterPersonas;

  /// No description provided for @horizonteInboxFilterPc.
  ///
  /// In en, this message translates to:
  /// **'PC'**
  String get horizonteInboxFilterPc;

  /// No description provided for @horizonteInboxEmptyUnread.
  ///
  /// In en, this message translates to:
  /// **'You\'re all caught up. No unread items right now.'**
  String get horizonteInboxEmptyUnread;

  /// No description provided for @horizonteInboxEmptyPersonas.
  ///
  /// In en, this message translates to:
  /// **'No persona updates yet.'**
  String get horizonteInboxEmptyPersonas;

  /// No description provided for @horizonteInboxEmptyPc.
  ///
  /// In en, this message translates to:
  /// **'Nothing from your PC right now.'**
  String get horizonteInboxEmptyPc;

  /// No description provided for @horizonteOrbitSyncInProgress.
  ///
  /// In en, this message translates to:
  /// **'Sync in progress'**
  String get horizonteOrbitSyncInProgress;

  /// No description provided for @tagTreeTitle.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagTreeTitle;

  /// No description provided for @tagTreeEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tags yet. Tag a record with area/project to see the tree.'**
  String get tagTreeEmpty;

  /// No description provided for @navChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get navChat;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile and settings'**
  String get navProfile;

  /// No description provided for @chatWithSegundaMente.
  ///
  /// In en, this message translates to:
  /// **'Chat with Segunda Mente'**
  String get chatWithSegundaMente;

  /// No description provided for @captureButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Capture'**
  String get captureButtonLabel;

  /// No description provided for @lockUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock Segunda Mente'**
  String get lockUnlockTitle;

  /// No description provided for @lockConfirmIdentity.
  ///
  /// In en, this message translates to:
  /// **'Confirm your identity to see your records.'**
  String get lockConfirmIdentity;

  /// No description provided for @lockUseBiometrics.
  ///
  /// In en, this message translates to:
  /// **'Use biometrics'**
  String get lockUseBiometrics;

  /// No description provided for @lockUsePin.
  ///
  /// In en, this message translates to:
  /// **'Use PIN'**
  String get lockUsePin;

  /// No description provided for @lockEnterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN'**
  String get lockEnterPin;

  /// No description provided for @lockWrongPin.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Wrong PIN · {count} attempt left} other{Wrong PIN · {count} attempts left}}'**
  String lockWrongPin(int count);

  /// No description provided for @lockForgotPin.
  ///
  /// In en, this message translates to:
  /// **'I forgot my PIN'**
  String get lockForgotPin;

  /// No description provided for @lockForgotPinTitle.
  ///
  /// In en, this message translates to:
  /// **'The PIN cannot be recovered'**
  String get lockForgotPinTitle;

  /// No description provided for @lockForgotPinBody.
  ///
  /// In en, this message translates to:
  /// **'For security, the PIN cannot be reset here. If biometrics are on, use them to get in and change the PIN in Settings. Without biometrics, only clearing the app data in Android restores access, and that erases local records (restore a backup afterwards).'**
  String get lockForgotPinBody;

  /// No description provided for @lockTempBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Access temporarily blocked'**
  String get lockTempBlockedTitle;

  /// No description provided for @lockTempBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'Try again in a moment to protect your records.'**
  String get lockTempBlockedBody;

  /// No description provided for @lockAvailableIn.
  ///
  /// In en, this message translates to:
  /// **'{seconds, plural, one{Access returns in {seconds} second} other{Access returns in {seconds} seconds}}'**
  String lockAvailableIn(int seconds);

  /// No description provided for @lockDeleteDigit.
  ///
  /// In en, this message translates to:
  /// **'Delete digit'**
  String get lockDeleteDigit;

  /// No description provided for @lockBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get lockBack;

  /// No description provided for @locationContextSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use an approximate area to give your records context.'**
  String get locationContextSubtitle;

  /// No description provided for @locationTestingTitle.
  ///
  /// In en, this message translates to:
  /// **'Looking for an approximate position…'**
  String get locationTestingTitle;

  /// No description provided for @locationTestingHint.
  ///
  /// In en, this message translates to:
  /// **'This can take a few seconds.'**
  String get locationTestingHint;

  /// No description provided for @locationCancelTest.
  ///
  /// In en, this message translates to:
  /// **'Cancel test'**
  String get locationCancelTest;

  /// No description provided for @locationTestAgain.
  ///
  /// In en, this message translates to:
  /// **'Test again'**
  String get locationTestAgain;

  /// No description provided for @locationTestResultTitle.
  ///
  /// In en, this message translates to:
  /// **'Test result'**
  String get locationTestResultTitle;

  /// No description provided for @locationApproxNote.
  ///
  /// In en, this message translates to:
  /// **'Approximate location is used only as context when turned on.'**
  String get locationApproxNote;

  /// No description provided for @locationOsmLine.
  ///
  /// In en, this message translates to:
  /// **'Map and search: OpenStreetMap'**
  String get locationOsmLine;

  /// No description provided for @activityMenu.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activityMenu;

  /// No description provided for @activityHeading.
  ///
  /// In en, this message translates to:
  /// **'Background activity'**
  String get activityHeading;

  /// No description provided for @activityUpdatedNow.
  ///
  /// In en, this message translates to:
  /// **'Updated just now'**
  String get activityUpdatedNow;

  /// No description provided for @activitySectionRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get activitySectionRunning;

  /// No description provided for @activitySectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get activitySectionFailed;

  /// No description provided for @activityStartedAgo.
  ///
  /// In en, this message translates to:
  /// **'started {elapsed} ago'**
  String activityStartedAgo(Object elapsed);

  /// No description provided for @activityRetryProgress.
  ///
  /// In en, this message translates to:
  /// **'Attempt {count} of {max}'**
  String activityRetryProgress(int count, int max);

  /// No description provided for @activityFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Could not finish.'**
  String get activityFailedBody;

  /// No description provided for @activityEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No recent activity'**
  String get activityEmptyTitle;

  /// No description provided for @activityEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'When Segunda Mente organizes records, you will see the progress here.'**
  String get activityEmptyBody;

  /// No description provided for @activityBackToTimeline.
  ///
  /// In en, this message translates to:
  /// **'Back to the timeline'**
  String get activityBackToTimeline;

  /// No description provided for @activityLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the activity.'**
  String get activityLoadFailed;

  /// No description provided for @activityTaskAddRecord.
  ///
  /// In en, this message translates to:
  /// **'Organize record'**
  String get activityTaskAddRecord;

  /// No description provided for @activityTaskChat.
  ///
  /// In en, this message translates to:
  /// **'Reply in the conversation'**
  String get activityTaskChat;

  /// No description provided for @activityTaskComment.
  ///
  /// In en, this message translates to:
  /// **'Write a comment'**
  String get activityTaskComment;

  /// No description provided for @activityTaskCharacter.
  ///
  /// In en, this message translates to:
  /// **'Character activity'**
  String get activityTaskCharacter;

  /// No description provided for @activityTaskOther.
  ///
  /// In en, this message translates to:
  /// **'Background task'**
  String get activityTaskOther;

  /// No description provided for @sendReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review before sending'**
  String get sendReviewTitle;

  /// No description provided for @sendNothingWithoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Nothing is sent without your confirmation.'**
  String get sendNothingWithoutConfirm;

  /// No description provided for @sendBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get sendBack;

  /// No description provided for @sendNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get sendNow;

  /// No description provided for @globalSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get globalSearchTitle;

  /// No description provided for @globalSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search everything'**
  String get globalSearchHint;

  /// No description provided for @globalSearchRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get globalSearchRecent;

  /// No description provided for @globalSearchClearRecent.
  ///
  /// In en, this message translates to:
  /// **'Clear recent'**
  String get globalSearchClearRecent;

  /// No description provided for @globalSearchResults.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get globalSearchResults;

  /// No description provided for @globalSearchCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} record} other{{count} records}}'**
  String globalSearchCount(int count);

  /// No description provided for @globalSearchGroupCards.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get globalSearchGroupCards;

  /// No description provided for @globalSearchGroupKnowledge.
  ///
  /// In en, this message translates to:
  /// **'Knowledge'**
  String get globalSearchGroupKnowledge;

  /// No description provided for @globalSearchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No records found'**
  String get globalSearchNoResults;

  /// No description provided for @globalSearchNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Try other terms or check the spelling.'**
  String get globalSearchNoResultsHint;

  /// No description provided for @globalSearchClearQuery.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get globalSearchClearQuery;

  /// No description provided for @globalSearchOpen.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get globalSearchOpen;

  /// No description provided for @globalSearchFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get globalSearchFilterAll;

  /// No description provided for @globalSearchFilterTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get globalSearchFilterTimeline;

  /// No description provided for @globalSearchFilterKnowledge.
  ///
  /// In en, this message translates to:
  /// **'Knowledge'**
  String get globalSearchFilterKnowledge;

  /// No description provided for @globalSearchFilterHasPhoto.
  ///
  /// In en, this message translates to:
  /// **'Has photo'**
  String get globalSearchFilterHasPhoto;

  /// No description provided for @globalSearchFilterHasAudio.
  ///
  /// In en, this message translates to:
  /// **'Has audio'**
  String get globalSearchFilterHasAudio;

  /// No description provided for @globalSearchFilterLast7Days.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get globalSearchFilterLast7Days;

  /// No description provided for @globalSearchFilterLast30Days.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get globalSearchFilterLast30Days;

  /// No description provided for @globalSearchFilterThisYear.
  ///
  /// In en, this message translates to:
  /// **'This year'**
  String get globalSearchFilterThisYear;

  /// No description provided for @globalSearchFilterTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get globalSearchFilterTags;

  /// No description provided for @globalSearchFilterTagsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 tag} other{{count} tags}}'**
  String globalSearchFilterTagsCount(int count);

  /// No description provided for @globalSearchFilterTagSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter by tags'**
  String get globalSearchFilterTagSheetTitle;

  /// No description provided for @globalSearchFilterTagEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tags available yet.'**
  String get globalSearchFilterTagEmpty;

  /// No description provided for @globalSearchFilterClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get globalSearchFilterClearAll;

  /// No description provided for @globalSearchFilterClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get globalSearchFilterClearFilters;

  /// No description provided for @globalSearchFilterActiveCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} active filter} other{{count} active filters}}'**
  String globalSearchFilterActiveCount(int count);

  /// No description provided for @globalSearchFilterNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'No results match the active filters. Clear filters to see all matches.'**
  String get globalSearchFilterNoResultsHint;

  /// No description provided for @globalSearchFilterGroupSemantics.
  ///
  /// In en, this message translates to:
  /// **'Search filters'**
  String get globalSearchFilterGroupSemantics;

  /// No description provided for @knowledgeReaderMeta.
  ///
  /// In en, this message translates to:
  /// **'Knowledge · Markdown · {minutes} min'**
  String knowledgeReaderMeta(int minutes);

  /// No description provided for @knowledgeReaderShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get knowledgeReaderShare;

  /// No description provided for @demoStepProgress.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of 3'**
  String demoStepProgress(int step);

  /// No description provided for @demoContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get demoContinue;

  /// No description provided for @guides.
  ///
  /// In en, this message translates to:
  /// **'Guides'**
  String get guides;

  /// No description provided for @noGuidesSaved.
  ///
  /// In en, this message translates to:
  /// **'No guides saved'**
  String get noGuidesSaved;

  /// No description provided for @userGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'User guide'**
  String get userGuideTitle;

  /// No description provided for @selectedFiles.
  ///
  /// In en, this message translates to:
  /// **'Selected files'**
  String get selectedFiles;

  /// No description provided for @plainTextFile.
  ///
  /// In en, this message translates to:
  /// **'Text file · TXT'**
  String get plainTextFile;

  /// No description provided for @reorderInsights.
  ///
  /// In en, this message translates to:
  /// **'Reorder'**
  String get reorderInsights;

  /// No description provided for @insightEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No insights yet'**
  String get insightEmptyTitle;

  /// No description provided for @insightEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Insights appear here on their own as you save records and the app finds patterns across them.'**
  String get insightEmptyBody;

  /// No description provided for @insightAnalyzeNow.
  ///
  /// In en, this message translates to:
  /// **'Analyze now'**
  String get insightAnalyzeNow;

  /// No description provided for @insightAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'Analyzing your records…'**
  String get insightAnalyzing;

  /// No description provided for @insightAnalyzeFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not request the analysis.'**
  String get insightAnalyzeFailed;

  /// No description provided for @insightRunNoPattern.
  ///
  /// In en, this message translates to:
  /// **'Last analysis, {when}: no pattern backed by two records. {reason}'**
  String insightRunNoPattern(Object when, Object reason);

  /// No description provided for @insightRunTooFew.
  ///
  /// In en, this message translates to:
  /// **'Last analysis, {when}: too few records to compare yet ({count} of {min}).'**
  String insightRunTooFew(Object when, Object count, Object min);

  /// No description provided for @insightRunNoModel.
  ///
  /// In en, this message translates to:
  /// **'Last analysis, {when}: no model configured.'**
  String insightRunNoModel(Object when);

  /// No description provided for @insightRunNoRecord.
  ///
  /// In en, this message translates to:
  /// **'Last analysis, {when}: no readable record to analyze.'**
  String insightRunNoRecord(Object when);

  /// No description provided for @insightRunSaved.
  ///
  /// In en, this message translates to:
  /// **'Last analysis, {when}: generated insights.'**
  String insightRunSaved(Object when);

  /// No description provided for @insightRunFailed.
  ///
  /// In en, this message translates to:
  /// **'Last analysis, {when}: did not finish. Try again.'**
  String insightRunFailed(Object when);

  /// No description provided for @insightMapNoData.
  ///
  /// In en, this message translates to:
  /// **'This insight has no locations to show yet.'**
  String get insightMapNoData;

  /// No description provided for @viewActivity.
  ///
  /// In en, this message translates to:
  /// **'View activity'**
  String get viewActivity;

  /// No description provided for @pdfSendTitle.
  ///
  /// In en, this message translates to:
  /// **'Send the PDF to be read?'**
  String get pdfSendTitle;

  /// No description provided for @pdfSendBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" leaves the phone and goes to the chat model you set up, which copies the text of each page. The original stays here and nothing is sent before you confirm.'**
  String pdfSendBody(Object name);

  /// No description provided for @pdfSendButton.
  ///
  /// In en, this message translates to:
  /// **'Send PDF'**
  String get pdfSendButton;

  /// No description provided for @pdfLargeBody.
  ///
  /// In en, this message translates to:
  /// **'This file is {size} MB and may be slow and cost more. Send it anyway?'**
  String pdfLargeBody(Object size);

  /// No description provided for @pdfReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the PDF…'**
  String get pdfReading;

  /// No description provided for @pdfNoText.
  ///
  /// In en, this message translates to:
  /// **'This PDF has no selectable text (it looks scanned). Nothing was saved.'**
  String get pdfNoText;

  /// No description provided for @pdfModelCannotRead.
  ///
  /// In en, this message translates to:
  /// **'The active model cannot read PDFs. Use ChatGPT (Codex) in the settings.'**
  String get pdfModelCannotRead;

  /// No description provided for @importingTranscript.
  ///
  /// In en, this message translates to:
  /// **'Importing transcript…'**
  String get importingTranscript;

  /// No description provided for @transcriptImportFailed.
  ///
  /// In en, this message translates to:
  /// **'This transcript could not be saved.'**
  String get transcriptImportFailed;

  /// No description provided for @markdownFileType.
  ///
  /// In en, this message translates to:
  /// **'Markdown file'**
  String get markdownFileType;

  /// No description provided for @sharePosterFormat.
  ///
  /// In en, this message translates to:
  /// **'Current format: {format}'**
  String sharePosterFormat(Object format);

  /// No description provided for @sharePosterBranding.
  ///
  /// In en, this message translates to:
  /// **'Branding: {state}'**
  String sharePosterBranding(Object state);

  /// No description provided for @sharePosterVisible.
  ///
  /// In en, this message translates to:
  /// **'shown'**
  String get sharePosterVisible;

  /// No description provided for @sharePosterHidden.
  ///
  /// In en, this message translates to:
  /// **'hidden'**
  String get sharePosterHidden;

  /// No description provided for @sharedFromMemex.
  ///
  /// In en, this message translates to:
  /// **'Shared from Segunda Mente'**
  String get sharedFromMemex;

  /// No description provided for @voiceStart.
  ///
  /// In en, this message translates to:
  /// **'Record audio'**
  String get voiceStart;

  /// No description provided for @voiceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop and transcribe'**
  String get voiceStop;

  /// No description provided for @voiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording… tap the microphone to stop'**
  String get voiceRecording;

  /// No description provided for @voiceTranscribing.
  ///
  /// In en, this message translates to:
  /// **'Transcribing…'**
  String get voiceTranscribing;

  /// No description provided for @voiceMicDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission denied. Enable it in this app\'s settings.'**
  String get voiceMicDenied;

  /// No description provided for @voiceNothingHeard.
  ///
  /// In en, this message translates to:
  /// **'No speech was recognised. Try again.'**
  String get voiceNothingHeard;

  /// No description provided for @youLabel.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get youLabel;

  /// No description provided for @routineStreakDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} day streak} other{{count} days streak}}'**
  String routineStreakDays(int count);

  /// No description provided for @topicsTitle.
  ///
  /// In en, this message translates to:
  /// **'Topics and projects'**
  String get topicsTitle;

  /// No description provided for @topicsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No topic yet. Create one to group sessions that belong together.'**
  String get topicsEmpty;

  /// No description provided for @topicNew.
  ///
  /// In en, this message translates to:
  /// **'New topic'**
  String get topicNew;

  /// No description provided for @topicNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get topicNameLabel;

  /// No description provided for @topicIsProject.
  ///
  /// In en, this message translates to:
  /// **'This is a project'**
  String get topicIsProject;

  /// No description provided for @topicKindProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get topicKindProject;

  /// No description provided for @topicKindTopic.
  ///
  /// In en, this message translates to:
  /// **'Topic'**
  String get topicKindTopic;

  /// No description provided for @topicRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get topicRename;

  /// No description provided for @topicDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The topic is deleted. The sessions stay as they are.'**
  String get topicDeleteBody;

  /// No description provided for @topicNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use a name that is not empty or already taken.'**
  String get topicNameInvalid;

  /// No description provided for @topicSessionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No session yet. Import a transcript or start a chat first.'**
  String get topicSessionsEmpty;

  /// No description provided for @topicSessionsHint.
  ///
  /// In en, this message translates to:
  /// **'Mark the sessions that belong to this topic.'**
  String get topicSessionsHint;

  /// No description provided for @topicSessionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no sessions} one{{count} session} other{{count} sessions}}'**
  String topicSessionCount(int count);

  /// No description provided for @savedViewsTitle.
  ///
  /// In en, this message translates to:
  /// **'Saved views'**
  String get savedViewsTitle;

  /// No description provided for @savedViewsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No saved view yet. Create one with the tags a card must have all at once.'**
  String get savedViewsEmpty;

  /// No description provided for @savedViewNew.
  ///
  /// In en, this message translates to:
  /// **'New view'**
  String get savedViewNew;

  /// No description provided for @savedViewNameLabel.
  ///
  /// In en, this message translates to:
  /// **'View name'**
  String get savedViewNameLabel;

  /// No description provided for @savedViewPickTags.
  ///
  /// In en, this message translates to:
  /// **'Mark the tags. A card needs all of them to appear.'**
  String get savedViewPickTags;

  /// No description provided for @savedViewInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use a name that is not empty or already taken, and mark at least one tag.'**
  String get savedViewInvalid;

  /// No description provided for @savedViewNoTags.
  ///
  /// In en, this message translates to:
  /// **'No tags yet. Tags appear after your records get them.'**
  String get savedViewNoTags;

  /// No description provided for @savedViewDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The view is deleted. Your records are not touched.'**
  String get savedViewDeleteBody;

  /// No description provided for @glossaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Term dictionary'**
  String get glossaryTitle;

  /// No description provided for @glossaryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No term yet. Add names, acronyms and products so reports spell them right.'**
  String get glossaryEmpty;

  /// No description provided for @glossaryAddLabel.
  ///
  /// In en, this message translates to:
  /// **'New term'**
  String get glossaryAddLabel;

  /// No description provided for @glossaryAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get glossaryAdd;

  /// No description provided for @glossaryCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of {max} terms'**
  String glossaryCount(int count, int max);

  /// No description provided for @glossaryRejected.
  ///
  /// In en, this message translates to:
  /// **'Not added: empty, repeated, more than one line, longer than 60 characters, or the list is full (50).'**
  String get glossaryRejected;

  /// No description provided for @glossaryPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'What the model receives'**
  String get glossaryPreviewTitle;

  /// No description provided for @glossaryPreviewNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing is added to the request.'**
  String get glossaryPreviewNone;

  /// No description provided for @glossaryRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {term}'**
  String glossaryRemove(String term);

  /// No description provided for @correctionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Review corrections'**
  String get correctionsTitle;

  /// No description provided for @correctionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No correction to propose. Add names to the term dictionary and they are matched against this transcript.'**
  String get correctionsEmpty;

  /// No description provided for @correctionsHint.
  ///
  /// In en, this message translates to:
  /// **'Mark the swaps you want. The original file never changes; new reports read the corrected text.'**
  String get correctionsHint;

  /// No description provided for @correctionsSave.
  ///
  /// In en, this message translates to:
  /// **'Save corrections'**
  String get correctionsSave;

  /// No description provided for @correctionsSaved.
  ///
  /// In en, this message translates to:
  /// **'Corrections saved.'**
  String get correctionsSaved;

  /// No description provided for @correctionsRefused.
  ///
  /// In en, this message translates to:
  /// **'A correction no longer fits the text and was not saved.'**
  String get correctionsRefused;

  /// No description provided for @correctionsOpen.
  ///
  /// In en, this message translates to:
  /// **'Review corrections'**
  String get correctionsOpen;

  /// No description provided for @linkPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Link previews'**
  String get linkPreviewTitle;

  /// No description provided for @linkPreviewDesc.
  ///
  /// In en, this message translates to:
  /// **'Off by default. When on, the app opens the link address from this device to read the page title, so the site sees your network address. Local and private addresses are always refused.'**
  String get linkPreviewDesc;

  /// No description provided for @semanticSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Semantic search'**
  String get semanticSearchTitle;

  /// No description provided for @semanticSearchDescription.
  ///
  /// In en, this message translates to:
  /// **'Optional. Downloads about 127 MB once. Afterward, text and searches stay on this device; nothing is sent to a model.'**
  String get semanticSearchDescription;

  /// No description provided for @semanticSearchStatusOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get semanticSearchStatusOff;

  /// No description provided for @semanticSearchStatusDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading the local model... {percent}%'**
  String semanticSearchStatusDownloading(int percent);

  /// No description provided for @semanticSearchStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Model ready. Searches run on this device.'**
  String get semanticSearchStatusReady;

  /// No description provided for @semanticSearchStatusError.
  ///
  /// In en, this message translates to:
  /// **'Could not prepare the model. Try again.'**
  String get semanticSearchStatusError;

  /// No description provided for @semanticSearchDeleteModel.
  ///
  /// In en, this message translates to:
  /// **'Delete downloaded model'**
  String get semanticSearchDeleteModel;

  /// No description provided for @propLink.
  ///
  /// In en, this message translates to:
  /// **'Has a link'**
  String get propLink;

  /// No description provided for @propTask.
  ///
  /// In en, this message translates to:
  /// **'Is a task'**
  String get propTask;

  /// No description provided for @propOpenTask.
  ///
  /// In en, this message translates to:
  /// **'Open task'**
  String get propOpenTask;

  /// No description provided for @propCode.
  ///
  /// In en, this message translates to:
  /// **'Has code'**
  String get propCode;

  /// No description provided for @savedViewPickProps.
  ///
  /// In en, this message translates to:
  /// **'Or mark what the card must be:'**
  String get savedViewPickProps;

  /// No description provided for @threadDocsSection.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get threadDocsSection;

  /// No description provided for @threadDocCreate.
  ///
  /// In en, this message translates to:
  /// **'Create document'**
  String get threadDocCreate;

  /// No description provided for @threadDocCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a document from this conversation?'**
  String get threadDocCreateTitle;

  /// No description provided for @threadDocCreateBody.
  ///
  /// In en, this message translates to:
  /// **'The comments so far and the record text go to your chat model. Nothing is created before you confirm.'**
  String get threadDocCreateBody;

  /// No description provided for @threadDocInstructionHint.
  ///
  /// In en, this message translates to:
  /// **'What should it be? (proposal, summary...)'**
  String get threadDocInstructionHint;

  /// No description provided for @threadDocInstructionDefault.
  ///
  /// In en, this message translates to:
  /// **'Put this conversation together in a document'**
  String get threadDocInstructionDefault;

  /// No description provided for @threadDocPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing the document...'**
  String get threadDocPreparing;

  /// No description provided for @threadDocVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {n}'**
  String threadDocVersion(Object n);

  /// No description provided for @threadDocByModel.
  ///
  /// In en, this message translates to:
  /// **'Written by the model'**
  String get threadDocByModel;

  /// No description provided for @threadDocByUser.
  ///
  /// In en, this message translates to:
  /// **'Edited by you'**
  String get threadDocByUser;

  /// No description provided for @threadDocWarnings.
  ///
  /// In en, this message translates to:
  /// **'Citations that could not be checked: {list}'**
  String threadDocWarnings(Object list);

  /// No description provided for @threadDocOriginDeleted.
  ///
  /// In en, this message translates to:
  /// **'The original record was deleted.'**
  String get threadDocOriginDeleted;

  /// No description provided for @threadDocRevise.
  ///
  /// In en, this message translates to:
  /// **'Ask for a change'**
  String get threadDocRevise;

  /// No description provided for @threadDocReviseHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. change only the conclusion'**
  String get threadDocReviseHint;

  /// No description provided for @threadDocEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit by hand'**
  String get threadDocEdit;

  /// No description provided for @threadDocContentLabel.
  ///
  /// In en, this message translates to:
  /// **'Document content'**
  String get threadDocContentLabel;

  /// No description provided for @threadDocSaveVersion.
  ///
  /// In en, this message translates to:
  /// **'Save as new version'**
  String get threadDocSaveVersion;

  /// No description provided for @threadDocStale.
  ///
  /// In en, this message translates to:
  /// **'The document changed while you were editing. Reload it before saving again.'**
  String get threadDocStale;

  /// No description provided for @threadDocExport.
  ///
  /// In en, this message translates to:
  /// **'Export this version'**
  String get threadDocExport;

  /// No description provided for @threadDocDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete document'**
  String get threadDocDelete;

  /// No description provided for @threadDocDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Delete this document and all its versions? The record is not changed.'**
  String get threadDocDeleteMessage;

  /// No description provided for @threadDocFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not finish. Try again.'**
  String get threadDocFailed;

  /// No description provided for @threadDocRelatedFind.
  ///
  /// In en, this message translates to:
  /// **'Find related records'**
  String get threadDocRelatedFind;

  /// No description provided for @threadDocRelatedNone.
  ///
  /// In en, this message translates to:
  /// **'No related records found.'**
  String get threadDocRelatedNone;

  /// No description provided for @threadDocRelatedNote.
  ///
  /// In en, this message translates to:
  /// **'Only the ticked records are sent to the model.'**
  String get threadDocRelatedNote;

  /// No description provided for @threadDocLargePdf.
  ///
  /// In en, this message translates to:
  /// **'The PDF is large ({size} MB) and the AI has not read it yet. Sending it may take time and cost.'**
  String threadDocLargePdf(Object size);

  /// No description provided for @threadDocLargePdfSend.
  ///
  /// In en, this message translates to:
  /// **'Send PDF to the model'**
  String get threadDocLargePdfSend;

  /// No description provided for @threadDocKeepTitle.
  ///
  /// In en, this message translates to:
  /// **'This record has documents'**
  String get threadDocKeepTitle;

  /// No description provided for @threadDocKeepBody.
  ///
  /// In en, this message translates to:
  /// **'{count} document(s) were made from this record. Keep them, marked as \"original deleted\", or delete them together?'**
  String threadDocKeepBody(Object count);

  /// No description provided for @threadDocKeepYes.
  ///
  /// In en, this message translates to:
  /// **'Keep documents'**
  String get threadDocKeepYes;

  /// No description provided for @threadDocKeepNo.
  ///
  /// In en, this message translates to:
  /// **'Delete together'**
  String get threadDocKeepNo;

  /// No description provided for @threadDocFromTextTitle.
  ///
  /// In en, this message translates to:
  /// **'Create a document?'**
  String get threadDocFromTextTitle;

  /// No description provided for @threadDocFromTextBody.
  ///
  /// In en, this message translates to:
  /// **'It looks like you asked for a document. Create it from this conversation? Nothing is sent before you confirm.'**
  String get threadDocFromTextBody;

  /// No description provided for @threadDocFromTextYes.
  ///
  /// In en, this message translates to:
  /// **'Create document'**
  String get threadDocFromTextYes;

  /// No description provided for @threadDocFromTextNo.
  ///
  /// In en, this message translates to:
  /// **'Just comment'**
  String get threadDocFromTextNo;

  /// No description provided for @duplexTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice conversation'**
  String get duplexTitle;

  /// No description provided for @duplexOpen.
  ///
  /// In en, this message translates to:
  /// **'Open voice conversation'**
  String get duplexOpen;

  /// No description provided for @duplexIntro.
  ///
  /// In en, this message translates to:
  /// **'You speak, the assistant answers aloud. While it speaks the microphone is off; tap Interrupt to silence the answer and speak again. Audio stays in memory only and is not recorded; the text of the conversation goes to the chat history. The assistant only looks things up: it does not create or change records.'**
  String get duplexIntro;

  /// No description provided for @duplexRouteTranscriptionLocal.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get duplexRouteTranscriptionLocal;

  /// No description provided for @duplexRouteTranscriptionLocalDetail.
  ///
  /// In en, this message translates to:
  /// **'Audio does not leave the phone.'**
  String get duplexRouteTranscriptionLocalDetail;

  /// No description provided for @duplexRouteSpeech.
  ///
  /// In en, this message translates to:
  /// **'Answer voice'**
  String get duplexRouteSpeech;

  /// No description provided for @duplexRouteSpeechValue.
  ///
  /// In en, this message translates to:
  /// **'Android system voice'**
  String get duplexRouteSpeechValue;

  /// No description provided for @duplexRouteSpeechDetail.
  ///
  /// In en, this message translates to:
  /// **'The answer text is read by the speech engine configured on the phone.'**
  String get duplexRouteSpeechDetail;

  /// No description provided for @duplexStart.
  ///
  /// In en, this message translates to:
  /// **'Start conversation'**
  String get duplexStart;

  /// No description provided for @duplexPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get duplexPause;

  /// No description provided for @duplexResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get duplexResume;

  /// No description provided for @duplexCancel.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get duplexCancel;

  /// No description provided for @duplexStateIdle.
  ///
  /// In en, this message translates to:
  /// **'Microphone off'**
  String get duplexStateIdle;

  /// No description provided for @duplexStateStarting.
  ///
  /// In en, this message translates to:
  /// **'Opening the microphone…'**
  String get duplexStateStarting;

  /// No description provided for @duplexStateListening.
  ///
  /// In en, this message translates to:
  /// **'Listening — microphone on'**
  String get duplexStateListening;

  /// No description provided for @duplexStateThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking — microphone on, audio discarded'**
  String get duplexStateThinking;

  /// No description provided for @duplexStateSpeaking.
  ///
  /// In en, this message translates to:
  /// **'Speaking — microphone off'**
  String get duplexStateSpeaking;

  /// No description provided for @duplexInterrupt.
  ///
  /// In en, this message translates to:
  /// **'Interrupt and speak'**
  String get duplexInterrupt;

  /// No description provided for @duplexStatePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused — microphone off'**
  String get duplexStatePaused;

  /// No description provided for @duplexHeard.
  ///
  /// In en, this message translates to:
  /// **'You said'**
  String get duplexHeard;

  /// No description provided for @duplexReply.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get duplexReply;

  /// No description provided for @duplexErrorFailed.
  ///
  /// In en, this message translates to:
  /// **'The voice conversation stopped because of an error. The microphone was turned off.'**
  String get duplexErrorFailed;

  /// No description provided for @todoShortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Todo shortcuts'**
  String get todoShortcutsTitle;

  /// No description provided for @todoShortcutsDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the date and time shortcuts shown when scheduling a task.'**
  String get todoShortcutsDescription;

  /// No description provided for @todoShortcutsDaysTitle.
  ///
  /// In en, this message translates to:
  /// **'Day shortcuts'**
  String get todoShortcutsDaysTitle;

  /// No description provided for @todoShortcutsTimesTitle.
  ///
  /// In en, this message translates to:
  /// **'Time shortcuts'**
  String get todoShortcutsTimesTitle;

  /// No description provided for @todoShortcutsAlertTitle.
  ///
  /// In en, this message translates to:
  /// **'Default alert'**
  String get todoShortcutsAlertTitle;

  /// No description provided for @todoShortcutsTimezone.
  ///
  /// In en, this message translates to:
  /// **'Time zone'**
  String get todoShortcutsTimezone;

  /// No description provided for @todoShortcutsTimezoneValue.
  ///
  /// In en, this message translates to:
  /// **'America/Sao_Paulo'**
  String get todoShortcutsTimezoneValue;

  /// No description provided for @todoShortcutToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todoShortcutToday;

  /// No description provided for @todoShortcutTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get todoShortcutTomorrow;

  /// No description provided for @todoShortcutInThreeDays.
  ///
  /// In en, this message translates to:
  /// **'In 3 days'**
  String get todoShortcutInThreeDays;

  /// No description provided for @todoShortcutNextMonday.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get todoShortcutNextMonday;

  /// No description provided for @todoNoTime.
  ///
  /// In en, this message translates to:
  /// **'No time: day task, no alarm.'**
  String get todoNoTime;

  /// No description provided for @todoTimeRequiresDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a date before setting a time.'**
  String get todoTimeRequiresDate;

  /// No description provided for @todoTimeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the time as HH:mm.'**
  String get todoTimeInvalid;

  /// No description provided for @todoRepeatNone.
  ///
  /// In en, this message translates to:
  /// **'Does not repeat'**
  String get todoRepeatNone;

  /// No description provided for @todoRepeatDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get todoRepeatDaily;

  /// No description provided for @todoRepeatWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get todoRepeatWeekly;

  /// No description provided for @todoRepeatMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get todoRepeatMonthly;

  /// No description provided for @todoMonthlyDayRule.
  ///
  /// In en, this message translates to:
  /// **'If the day does not exist in a month, use its last day.'**
  String get todoMonthlyDayRule;

  /// No description provided for @todoRepeatRequiresDate.
  ///
  /// In en, this message translates to:
  /// **'Choose a date shortcut or enter a valid date before saving a repeating task.'**
  String get todoRepeatRequiresDate;

  /// No description provided for @todoShortcutsAlertBefore.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min before'**
  String todoShortcutsAlertBefore(Object minutes);

  /// No description provided for @todoShortcutsAlertAtTime.
  ///
  /// In en, this message translates to:
  /// **'At the task time'**
  String get todoShortcutsAlertAtTime;

  /// No description provided for @todoShortcutsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load Todo shortcuts.'**
  String get todoShortcutsLoadFailed;

  /// No description provided for @todoShortcutsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save Todo shortcuts.'**
  String get todoShortcutsSaveFailed;

  /// No description provided for @todoRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get todoRetry;

  /// No description provided for @floatingOpenInApp.
  ///
  /// In en, this message translates to:
  /// **'Open in app'**
  String get floatingOpenInApp;

  /// No description provided for @floatingListening.
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get floatingListening;

  /// No description provided for @floatingListeningHint.
  ///
  /// In en, this message translates to:
  /// **'The message sends itself when speech ends.'**
  String get floatingListeningHint;

  /// No description provided for @floatingMicDenied.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission denied. Use the keyboard.'**
  String get floatingMicDenied;

  /// No description provided for @floatingModelMissing.
  ///
  /// In en, this message translates to:
  /// **'Download the voice model to talk. Use the keyboard for now.'**
  String get floatingModelMissing;

  /// No description provided for @floatingListenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not listen right now. Use the keyboard.'**
  String get floatingListenFailed;

  /// No description provided for @floatingCaptureNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get floatingCaptureNoteTitle;

  /// No description provided for @floatingCapturePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get floatingCapturePhotoTitle;

  /// No description provided for @floatingCapturePasteTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get floatingCapturePasteTitle;

  /// No description provided for @floatingCaptureTextHint.
  ///
  /// In en, this message translates to:
  /// **'Write what to keep'**
  String get floatingCaptureTextHint;

  /// No description provided for @floatingCapturePhotoTextHint.
  ///
  /// In en, this message translates to:
  /// **'Optional text'**
  String get floatingCapturePhotoTextHint;

  /// No description provided for @floatingCaptureSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get floatingCaptureSave;

  /// No description provided for @floatingCaptureCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get floatingCaptureCamera;

  /// No description provided for @floatingCaptureGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get floatingCaptureGallery;

  /// No description provided for @floatingCapturePasteEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to paste. Copy some text and try again.'**
  String get floatingCapturePasteEmpty;

  /// No description provided for @floatingCaptureSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save right now. Try again.'**
  String get floatingCaptureSaveFailed;

  /// No description provided for @lumenPairingTitle.
  ///
  /// In en, this message translates to:
  /// **'Lumen Pairing'**
  String get lumenPairingTitle;

  /// No description provided for @lumenPairingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Link your phone to Lumen on desktop via QR Code'**
  String get lumenPairingSubtitle;

  /// No description provided for @lumenPairingStatusUnpaired.
  ///
  /// In en, this message translates to:
  /// **'Not paired'**
  String get lumenPairingStatusUnpaired;

  /// No description provided for @lumenPairingStatusPaired.
  ///
  /// In en, this message translates to:
  /// **'Paired with {desktopName}'**
  String lumenPairingStatusPaired(String desktopName);

  /// No description provided for @lumenPairingStatusHintUnpaired.
  ///
  /// In en, this message translates to:
  /// **'Scan the QR Code shown in Settings → Android phone in Lumen or paste the pairing link.'**
  String get lumenPairingStatusHintUnpaired;

  /// No description provided for @lumenPairingRelayLabel.
  ///
  /// In en, this message translates to:
  /// **'Relay'**
  String get lumenPairingRelayLabel;

  /// No description provided for @lumenPairingLanHostLabel.
  ///
  /// In en, this message translates to:
  /// **'Saved LAN address'**
  String get lumenPairingLanHostLabel;

  /// No description provided for @lumenPairingDeviceIdLabel.
  ///
  /// In en, this message translates to:
  /// **'This device ID'**
  String get lumenPairingDeviceIdLabel;

  /// No description provided for @lumenPairingScanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR Code'**
  String get lumenPairingScanQr;

  /// No description provided for @lumenPairingPasteLink.
  ///
  /// In en, this message translates to:
  /// **'Paste pairing link'**
  String get lumenPairingPasteLink;

  /// No description provided for @lumenPairingRepair.
  ///
  /// In en, this message translates to:
  /// **'Pair again'**
  String get lumenPairingRepair;

  /// No description provided for @lumenPairingUnlink.
  ///
  /// In en, this message translates to:
  /// **'Unlink'**
  String get lumenPairingUnlink;

  /// No description provided for @lumenPairingPasteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste pairing link'**
  String get lumenPairingPasteDialogTitle;

  /// No description provided for @lumenPairingPasteHint.
  ///
  /// In en, this message translates to:
  /// **'coucou://pair?v=1&...'**
  String get lumenPairingPasteHint;

  /// No description provided for @lumenPairingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get lumenPairingConfirm;

  /// No description provided for @lumenPairingUnlinkConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlink from Lumen?'**
  String get lumenPairingUnlinkConfirmTitle;

  /// No description provided for @lumenPairingUnlinkConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The current mailbox will be revoked on the relay and this device will stop syncing until a new QR Code is scanned.'**
  String get lumenPairingUnlinkConfirmBody;

  /// No description provided for @lumenPairingPairedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Successfully paired with Lumen.'**
  String get lumenPairingPairedSuccess;

  /// No description provided for @lumenPairingUnlinkedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Device unlinked and mailbox revoked.'**
  String get lumenPairingUnlinkedSuccess;

  /// No description provided for @lumenPairingUnlinkedLocalOnlyWarning.
  ///
  /// In en, this message translates to:
  /// **'Unlinked on this device. Could not reach the relay right now; use \'Pair again\' on your PC if needed.'**
  String get lumenPairingUnlinkedLocalOnlyWarning;

  /// No description provided for @lumenPairingInvalidQrError.
  ///
  /// In en, this message translates to:
  /// **'Invalid pairing code or link.'**
  String get lumenPairingInvalidQrError;

  /// No description provided for @lumenPairingScannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the Lumen QR Code'**
  String get lumenPairingScannerTitle;

  /// No description provided for @lumenPairingLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading pairing status...'**
  String get lumenPairingLoading;

  /// No description provided for @todoSyncSavedOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Saved on device'**
  String get todoSyncSavedOnDevice;

  /// No description provided for @todoSyncSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get todoSyncSynced;

  /// No description provided for @todoSyncSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get todoSyncSyncing;

  /// No description provided for @todoSyncError.
  ///
  /// In en, this message translates to:
  /// **'Saved on device · sync failed'**
  String get todoSyncError;

  /// No description provided for @todoSyncRevoked.
  ///
  /// In en, this message translates to:
  /// **'Saved on device · pairing revoked'**
  String get todoSyncRevoked;

  /// No description provided for @todoSyncOffline.
  ///
  /// In en, this message translates to:
  /// **'Saved on device · offline'**
  String get todoSyncOffline;

  /// No description provided for @todoSyncPendingChanges.
  ///
  /// In en, this message translates to:
  /// **'Saved on device · {count} pending sync'**
  String todoSyncPendingChanges(int count);

  /// No description provided for @todoSyncNowButton.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get todoSyncNowButton;

  /// No description provided for @todoSyncLastSuccess.
  ///
  /// In en, this message translates to:
  /// **'Last synced at {time}'**
  String todoSyncLastSuccess(String time);

  /// No description provided for @todoConflictBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit conflict detected'**
  String get todoConflictBannerTitle;

  /// No description provided for @todoConflictBannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This task was edited here and on Lumen (PC). Choose which text to keep.'**
  String get todoConflictBannerSubtitle;

  /// No description provided for @todoConflictLocalLabel.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get todoConflictLocalLabel;

  /// No description provided for @todoConflictRemoteLabel.
  ///
  /// In en, this message translates to:
  /// **'On Lumen (PC)'**
  String get todoConflictRemoteLabel;

  /// No description provided for @todoConflictKeepLocal.
  ///
  /// In en, this message translates to:
  /// **'Keep from this device'**
  String get todoConflictKeepLocal;

  /// No description provided for @todoConflictUseRemote.
  ///
  /// In en, this message translates to:
  /// **'Use from PC'**
  String get todoConflictUseRemote;

  /// No description provided for @todoTextRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter what needs to be done.'**
  String get todoTextRequired;

  /// No description provided for @todoFilterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tasks match this priority.'**
  String get todoFilterEmpty;

  /// No description provided for @todoNewTask.
  ///
  /// In en, this message translates to:
  /// **'New task'**
  String get todoNewTask;

  /// No description provided for @todoEditorDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get todoEditorDate;

  /// No description provided for @todoEditorTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get todoEditorTime;

  /// No description provided for @todoAlertNone.
  ///
  /// In en, this message translates to:
  /// **'No early alert'**
  String get todoAlertNone;

  /// No description provided for @todoAlertOneHourBefore.
  ///
  /// In en, this message translates to:
  /// **'1 hour before'**
  String get todoAlertOneHourBefore;

  /// No description provided for @todoAlertOneDayBefore.
  ///
  /// In en, this message translates to:
  /// **'1 day before'**
  String get todoAlertOneDayBefore;

  /// No description provided for @todoAlertHoursBefore.
  ///
  /// In en, this message translates to:
  /// **'{hours} hours before'**
  String todoAlertHoursBefore(int hours);

  /// No description provided for @todoAlertCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get todoAlertCustom;

  /// No description provided for @todoAlertPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Early alert'**
  String get todoAlertPageTitle;

  /// No description provided for @todoAlertUnitMinutes.
  ///
  /// In en, this message translates to:
  /// **'minutes'**
  String get todoAlertUnitMinutes;

  /// No description provided for @todoAlertUnitHours.
  ///
  /// In en, this message translates to:
  /// **'hours'**
  String get todoAlertUnitHours;

  /// No description provided for @todoAlertDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get todoAlertDone;

  /// No description provided for @todoInOneHour.
  ///
  /// In en, this message translates to:
  /// **'In 1 hour'**
  String get todoInOneHour;

  /// No description provided for @todoInTwoHours.
  ///
  /// In en, this message translates to:
  /// **'In 2 hours'**
  String get todoInTwoHours;

  /// No description provided for @todoClearDate.
  ///
  /// In en, this message translates to:
  /// **'Remove date'**
  String get todoClearDate;

  /// No description provided for @todoClearTime.
  ///
  /// In en, this message translates to:
  /// **'Remove time'**
  String get todoClearTime;

  /// No description provided for @todoClearText.
  ///
  /// In en, this message translates to:
  /// **'Clear text'**
  String get todoClearText;

  /// No description provided for @todoRepeatSummaryDaily.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get todoRepeatSummaryDaily;

  /// No description provided for @todoRepeatSummaryWeekly.
  ///
  /// In en, this message translates to:
  /// **'Every {days}'**
  String todoRepeatSummaryWeekly(String days);

  /// No description provided for @todoRepeatSummaryWeeklyOne.
  ///
  /// In en, this message translates to:
  /// **'Every {day}'**
  String todoRepeatSummaryWeeklyOne(String day);

  /// No description provided for @todoRepeatSummaryMonthly.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get todoRepeatSummaryMonthly;

  /// No description provided for @activeAssistantTitle.
  ///
  /// In en, this message translates to:
  /// **'Active Assistant'**
  String get activeAssistantTitle;

  /// No description provided for @activeAssistantMorningBriefing.
  ///
  /// In en, this message translates to:
  /// **'Morning Briefing'**
  String get activeAssistantMorningBriefing;

  /// No description provided for @activeAssistantAfternoonBriefing.
  ///
  /// In en, this message translates to:
  /// **'Afternoon Briefing'**
  String get activeAssistantAfternoonBriefing;

  /// No description provided for @activeAssistantSilenceToday.
  ///
  /// In en, this message translates to:
  /// **'Silence today'**
  String get activeAssistantSilenceToday;

  /// No description provided for @activeAssistantClearSilence.
  ///
  /// In en, this message translates to:
  /// **'Clear silence'**
  String get activeAssistantClearSilence;

  /// No description provided for @activeAssistantSilencedNotice.
  ///
  /// In en, this message translates to:
  /// **'Assistant is silenced right now.'**
  String get activeAssistantSilencedNotice;

  /// No description provided for @activeAssistantDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get activeAssistantDismiss;

  /// No description provided for @activeAssistantSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Active Assistant settings'**
  String get activeAssistantSettingsTitle;

  /// No description provided for @activeAssistantSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Configure briefings, stalled task nudges, and persona suggestions.'**
  String get activeAssistantSettingsDescription;

  /// No description provided for @activeAssistantMorningLabel.
  ///
  /// In en, this message translates to:
  /// **'Morning briefing'**
  String get activeAssistantMorningLabel;

  /// No description provided for @activeAssistantAfternoonLabel.
  ///
  /// In en, this message translates to:
  /// **'Afternoon briefing'**
  String get activeAssistantAfternoonLabel;

  /// No description provided for @activeAssistantStalledSection.
  ///
  /// In en, this message translates to:
  /// **'Stalled tasks'**
  String get activeAssistantStalledSection;

  /// No description provided for @activeAssistantStalledDays.
  ///
  /// In en, this message translates to:
  /// **'{days}d stalled'**
  String activeAssistantStalledDays(int days);

  /// No description provided for @activeAssistantStalledThresholdLabel.
  ///
  /// In en, this message translates to:
  /// **'Days before a task is considered stalled'**
  String get activeAssistantStalledThresholdLabel;

  /// No description provided for @activeAssistantStalledDoToday.
  ///
  /// In en, this message translates to:
  /// **'Do today'**
  String get activeAssistantStalledDoToday;

  /// No description provided for @activeAssistantStalledSnooze.
  ///
  /// In en, this message translates to:
  /// **'Snooze reminder'**
  String get activeAssistantStalledSnooze;

  /// No description provided for @activeAssistantPersonaSection.
  ///
  /// In en, this message translates to:
  /// **'Persona suggestions'**
  String get activeAssistantPersonaSection;

  /// No description provided for @activeAssistantPersonaSuggestionsLabel.
  ///
  /// In en, this message translates to:
  /// **'Persona task suggestions'**
  String get activeAssistantPersonaSuggestionsLabel;

  /// No description provided for @activeAssistantPersonaDailyLimitLabel.
  ///
  /// In en, this message translates to:
  /// **'Daily suggestion limit'**
  String get activeAssistantPersonaDailyLimitLabel;

  /// No description provided for @activeAssistantQuietHoursLabel.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours'**
  String get activeAssistantQuietHoursLabel;

  /// No description provided for @activeAssistantQuietHoursStart.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours start'**
  String get activeAssistantQuietHoursStart;

  /// No description provided for @activeAssistantQuietHoursEnd.
  ///
  /// In en, this message translates to:
  /// **'Quiet hours end'**
  String get activeAssistantQuietHoursEnd;

  /// No description provided for @activeAssistantOverdueGroup.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get activeAssistantOverdueGroup;

  /// No description provided for @activeAssistantCommitmentsGroup.
  ///
  /// In en, this message translates to:
  /// **'Today\'s commitments'**
  String get activeAssistantCommitmentsGroup;

  /// No description provided for @activeAssistantPrioritiesGroup.
  ///
  /// In en, this message translates to:
  /// **'Priorities'**
  String get activeAssistantPrioritiesGroup;

  /// No description provided for @activeAssistantEmptyState.
  ///
  /// In en, this message translates to:
  /// **'All caught up! No active briefings, stalled tasks, or suggestions.'**
  String get activeAssistantEmptyState;

  /// No description provided for @activeAssistantSummaryBanner.
  ///
  /// In en, this message translates to:
  /// **'{count} assistant update(s)'**
  String activeAssistantSummaryBanner(int count);

  /// No description provided for @mediaLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Media library'**
  String get mediaLibraryTitle;

  /// No description provided for @mediaLibrarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Saved photos, PDFs, and audios'**
  String get mediaLibrarySubtitle;

  /// No description provided for @mediaLibraryFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mediaLibraryFilterAll;

  /// No description provided for @mediaLibraryFilterPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get mediaLibraryFilterPhotos;

  /// No description provided for @mediaLibraryFilterPdfs.
  ///
  /// In en, this message translates to:
  /// **'PDFs'**
  String get mediaLibraryFilterPdfs;

  /// No description provided for @mediaLibraryFilterAudios.
  ///
  /// In en, this message translates to:
  /// **'Audios'**
  String get mediaLibraryFilterAudios;

  /// No description provided for @mediaLibrarySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by file or record...'**
  String get mediaLibrarySearchHint;

  /// No description provided for @mediaLibraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No photos, PDFs, or audios saved yet.'**
  String get mediaLibraryEmpty;

  /// No description provided for @mediaLibraryNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No items match the current filter.'**
  String get mediaLibraryNoMatches;

  /// No description provided for @mediaLibraryOpenRecord.
  ///
  /// In en, this message translates to:
  /// **'Open record'**
  String get mediaLibraryOpenRecord;

  /// No description provided for @mediaLibraryShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get mediaLibraryShare;

  /// No description provided for @mediaLibraryPhotoCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo} other{{count} photos}}'**
  String mediaLibraryPhotoCount(int count);

  /// No description provided for @mediaLibraryItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String mediaLibraryItemCount(int count);

  /// No description provided for @activeAssistantStalledMany.
  ///
  /// In en, this message translates to:
  /// **'{count} stalled tasks'**
  String activeAssistantStalledMany(int count);

  /// No description provided for @activeAssistantNotifPermissionHint.
  ///
  /// In en, this message translates to:
  /// **'Active Assistant notices use their own channel. If they are blocked, turn notifications on in Android settings. The task list stays either way.'**
  String get activeAssistantNotifPermissionHint;

  /// No description provided for @activeAssistantMissingItem.
  ///
  /// In en, this message translates to:
  /// **'That notice is no longer in the Active Assistant. The list is open instead.'**
  String get activeAssistantMissingItem;

  /// No description provided for @googleAgendaTitle.
  ///
  /// In en, this message translates to:
  /// **'Google Agenda'**
  String get googleAgendaTitle;

  /// No description provided for @googleAgendaCalendarName.
  ///
  /// In en, this message translates to:
  /// **'primary'**
  String get googleAgendaCalendarName;

  /// No description provided for @googleAgendaNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Google Agenda is not configured on this phone yet. The owner\'s Google project has to allow this Android app. That setup stays out of the repository.'**
  String get googleAgendaNotConfigured;

  /// No description provided for @googleAgendaNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected.'**
  String get googleAgendaNotConnected;

  /// No description provided for @googleAgendaReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect Google Agenda.'**
  String get googleAgendaReconnect;

  /// No description provided for @googleAgendaOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection to Google Agenda.'**
  String get googleAgendaOffline;

  /// No description provided for @googleAgendaEmpty.
  ///
  /// In en, this message translates to:
  /// **'No events.'**
  String get googleAgendaEmpty;

  /// No description provided for @googleAgendaConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get googleAgendaConnect;

  /// No description provided for @googleAgendaDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get googleAgendaDisconnect;

  /// No description provided for @reminderDiagnosisTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminder check'**
  String get reminderDiagnosisTitle;

  /// No description provided for @reminderNotificationsLabel.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get reminderNotificationsLabel;

  /// No description provided for @reminderChannelLabel.
  ///
  /// In en, this message translates to:
  /// **'Task reminders channel'**
  String get reminderChannelLabel;

  /// No description provided for @reminderExactLabel.
  ///
  /// In en, this message translates to:
  /// **'Exact alarms'**
  String get reminderExactLabel;

  /// No description provided for @reminderStateOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get reminderStateOn;

  /// No description provided for @reminderStateOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get reminderStateOff;

  /// No description provided for @reminderStateUnverified.
  ///
  /// In en, this message translates to:
  /// **'Could not check'**
  String get reminderStateUnverified;

  /// No description provided for @reminderUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This device cannot show reminder state.'**
  String get reminderUnsupported;

  /// No description provided for @reminderGuideReady.
  ///
  /// In en, this message translates to:
  /// **'Reminders can be scheduled.'**
  String get reminderGuideReady;

  /// No description provided for @reminderGuideNotifications.
  ///
  /// In en, this message translates to:
  /// **'Turn on notifications for this app.'**
  String get reminderGuideNotifications;

  /// No description provided for @reminderGuideChannel.
  ///
  /// In en, this message translates to:
  /// **'Turn on the Task reminders channel.'**
  String get reminderGuideChannel;

  /// No description provided for @reminderGuideExact.
  ///
  /// In en, this message translates to:
  /// **'Turn on exact alarms so a real reminder can fire on time.'**
  String get reminderGuideExact;

  /// No description provided for @reminderGuideApproximate.
  ///
  /// In en, this message translates to:
  /// **'Reminders are active in approximate mode. Turn on exact alarms so they fire on time.'**
  String get reminderGuideApproximate;

  /// No description provided for @reminderSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed. A task is not marked as received unless this phone already has it.'**
  String get reminderSyncFailed;

  /// No description provided for @reminderOriginLocal.
  ///
  /// In en, this message translates to:
  /// **'Local task'**
  String get reminderOriginLocal;

  /// No description provided for @reminderOriginReceived.
  ///
  /// In en, this message translates to:
  /// **'Received from the other device'**
  String get reminderOriginReceived;

  /// No description provided for @reminderScheduleNone.
  ///
  /// In en, this message translates to:
  /// **'No alarm scheduled'**
  String get reminderScheduleNone;

  /// No description provided for @reminderScheduleUnverified.
  ///
  /// In en, this message translates to:
  /// **'Could not check the alarm'**
  String get reminderScheduleUnverified;

  /// No description provided for @reminderScheduleAt.
  ///
  /// In en, this message translates to:
  /// **'Alarm scheduled for {time}'**
  String reminderScheduleAt(String time);

  /// No description provided for @reminderInTray.
  ///
  /// In en, this message translates to:
  /// **'Notification is in the tray'**
  String get reminderInTray;

  /// No description provided for @reminderNotInTray.
  ///
  /// In en, this message translates to:
  /// **'Notification is not in the tray'**
  String get reminderNotInTray;

  /// No description provided for @reminderTrayUnverified.
  ///
  /// In en, this message translates to:
  /// **'Could not check the tray'**
  String get reminderTrayUnverified;

  /// No description provided for @reminderTestButton.
  ///
  /// In en, this message translates to:
  /// **'Test reminder'**
  String get reminderTestButton;

  /// No description provided for @reminderTestCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel test'**
  String get reminderTestCancel;

  /// No description provided for @reminderTestPosted.
  ///
  /// In en, this message translates to:
  /// **'Test notice posted. It is not a task.'**
  String get reminderTestPosted;

  /// No description provided for @reminderTestBlocked.
  ///
  /// In en, this message translates to:
  /// **'Test notice blocked. Turn on notifications and the Task reminders channel.'**
  String get reminderTestBlocked;

  /// No description provided for @reminderTestUnverified.
  ///
  /// In en, this message translates to:
  /// **'Could not verify whether the test notice was posted.'**
  String get reminderTestUnverified;

  /// No description provided for @reminderTestUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This device does not support reminder tests.'**
  String get reminderTestUnsupported;

  /// No description provided for @reminderTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminder test'**
  String get reminderTestTitle;

  /// No description provided for @reminderTestBody.
  ///
  /// In en, this message translates to:
  /// **'Synthetic notice. This is not a task.'**
  String get reminderTestBody;

  /// No description provided for @activeAssistantEditAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get activeAssistantEditAction;

  /// No description provided for @todoNotificationCompleted.
  ///
  /// In en, this message translates to:
  /// **'Task completed.'**
  String get todoNotificationCompleted;

  /// No description provided for @todoNotificationAlreadyCompleted.
  ///
  /// In en, this message translates to:
  /// **'This task is already completed.'**
  String get todoNotificationAlreadyCompleted;

  /// No description provided for @todoNotificationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This task was deleted or is no longer available.'**
  String get todoNotificationUnavailable;

  /// No description provided for @todoNotificationCompleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the task.'**
  String get todoNotificationCompleteFailed;

  /// No description provided for @todoNotificationSnoozed.
  ///
  /// In en, this message translates to:
  /// **'Reminder snoozed for 10 min.'**
  String get todoNotificationSnoozed;

  /// No description provided for @todoNotificationSnoozeFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not snooze the reminder.'**
  String get todoNotificationSnoozeFailed;

  /// No description provided for @todoTodayTimedSection.
  ///
  /// In en, this message translates to:
  /// **'Scheduled time'**
  String get todoTodayTimedSection;

  /// No description provided for @todoTodayUntimedSection.
  ///
  /// In en, this message translates to:
  /// **'Anytime'**
  String get todoTodayUntimedSection;

  /// No description provided for @todoTodayReviewUndated.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get todoTodayReviewUndated;

  /// No description provided for @todoUpcomingNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next 7 days'**
  String get todoUpcomingNextWeek;

  /// No description provided for @todoUpcomingLaterSection.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get todoUpcomingLaterSection;

  /// No description provided for @todoUpcomingGoToday.
  ///
  /// In en, this message translates to:
  /// **'Go to Today'**
  String get todoUpcomingGoToday;

  /// No description provided for @todoMoreMenuTooltip.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get todoMoreMenuTooltip;

  /// No description provided for @todoFilterOriginLabel.
  ///
  /// In en, this message translates to:
  /// **'Origin'**
  String get todoFilterOriginLabel;

  /// No description provided for @todoFilterOriginAll.
  ///
  /// In en, this message translates to:
  /// **'All origins'**
  String get todoFilterOriginAll;

  /// No description provided for @todoFilterOriginSource.
  ///
  /// In en, this message translates to:
  /// **'From entry'**
  String get todoFilterOriginSource;

  /// No description provided for @todoFilterOriginManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get todoFilterOriginManual;

  /// No description provided for @todoFilterEmptyDetail.
  ///
  /// In en, this message translates to:
  /// **'No tasks match the filter: {filters}.'**
  String todoFilterEmptyDetail(String filters);

  /// No description provided for @todoStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get todoStatusLabel;

  /// No description provided for @todoSourceOriginLabel.
  ///
  /// In en, this message translates to:
  /// **'Origin'**
  String get todoSourceOriginLabel;

  /// No description provided for @todoTodayTabOverdueSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Today, {count} overdue task} other{Today, {count} overdue tasks}}'**
  String todoTodayTabOverdueSemantics(int count);

  /// No description provided for @todoTodayTabOverdueTotalSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Today, {count} overdue task in total} other{Today, {count} overdue tasks in total}}'**
  String todoTodayTabOverdueTotalSemantics(int count);

  /// No description provided for @todoSectionHeaderWithCount.
  ///
  /// In en, this message translates to:
  /// **'{title} · {count}'**
  String todoSectionHeaderWithCount(String title, int count);

  /// No description provided for @todoSectionCountSuffix.
  ///
  /// In en, this message translates to:
  /// **' · {count}'**
  String todoSectionCountSuffix(int count);

  /// No description provided for @todoUpcomingTomorrowHeader.
  ///
  /// In en, this message translates to:
  /// **'{tomorrow} · {date}'**
  String todoUpcomingTomorrowHeader(String tomorrow, String date);

  /// No description provided for @todoInlineSeparator.
  ///
  /// In en, this message translates to:
  /// **' · '**
  String get todoInlineSeparator;

  /// No description provided for @todoDetailCompleteAction.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get todoDetailCompleteAction;

  /// No description provided for @todoDetailReopenAction.
  ///
  /// In en, this message translates to:
  /// **'Reopen'**
  String get todoDetailReopenAction;

  /// No description provided for @todoDetailReopenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reopen the task.'**
  String get todoDetailReopenFailed;

  /// No description provided for @activeAssistantRescheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Move due date to today?'**
  String get activeAssistantRescheduleTitle;

  /// No description provided for @activeAssistantRescheduleFromLabel.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get activeAssistantRescheduleFromLabel;

  /// No description provided for @activeAssistantRescheduleToLabel.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get activeAssistantRescheduleToLabel;

  /// No description provided for @activeAssistantRescheduleChange.
  ///
  /// In en, this message translates to:
  /// **'{from} → {to}'**
  String activeAssistantRescheduleChange(String from, String to);

  /// No description provided for @activeAssistantRescheduleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Move to today'**
  String get activeAssistantRescheduleConfirm;

  /// No description provided for @todoQuickMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get todoQuickMoreOptions;

  /// No description provided for @todoQuickDateChip.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get todoQuickDateChip;

  /// No description provided for @todoQuickClearDate.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get todoQuickClearDate;

  /// No description provided for @todoQuickSuggestionApply.
  ///
  /// In en, this message translates to:
  /// **'Use date: {date}'**
  String todoQuickSuggestionApply(String date);

  /// No description provided for @todoQuickSuggestionDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss date suggestion'**
  String get todoQuickSuggestionDismiss;

  /// No description provided for @todoEditorScheduleSection.
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get todoEditorScheduleSection;

  /// No description provided for @todoEditorReminderSection.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get todoEditorReminderSection;

  /// No description provided for @todoEditorRepeatSection.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get todoEditorRepeatSection;

  /// No description provided for @todoEditorAdvancedSection.
  ///
  /// In en, this message translates to:
  /// **'Advanced options'**
  String get todoEditorAdvancedSection;

  /// No description provided for @todoEditorAdvancedSummary.
  ///
  /// In en, this message translates to:
  /// **'Priority and subtasks'**
  String get todoEditorAdvancedSummary;

  /// No description provided for @todoAlertOccurrenceNote.
  ///
  /// In en, this message translates to:
  /// **'Applies to this occurrence ({date}) and kept for future occurrences in the series.'**
  String todoAlertOccurrenceNote(String date);

  /// No description provided for @activeAssistantPersonaSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New suggestions — nothing is added to your tasks until you confirm.'**
  String get activeAssistantPersonaSubtitle;

  /// No description provided for @activeAssistantSuggestionAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get activeAssistantSuggestionAccept;

  /// No description provided for @activeAssistantSuggestionIgnore.
  ///
  /// In en, this message translates to:
  /// **'Ignore'**
  String get activeAssistantSuggestionIgnore;

  /// No description provided for @personaMessagesChannelName.
  ///
  /// In en, this message translates to:
  /// **'Persona messages'**
  String get personaMessagesChannelName;

  /// No description provided for @personaDailyNotificationNeutralBody.
  ///
  /// In en, this message translates to:
  /// **'You have a new message'**
  String get personaDailyNotificationNeutralBody;

  /// No description provided for @personaDailyTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily message'**
  String get personaDailyTitle;

  /// No description provided for @personaDailyDesc.
  ///
  /// In en, this message translates to:
  /// **'Sends at most one message per day at an approximate local time. Uses neutral text on the lock screen and does not require exact alarm permission.'**
  String get personaDailyDesc;

  /// No description provided for @personaDailyEnableLabel.
  ///
  /// In en, this message translates to:
  /// **'Enable daily message'**
  String get personaDailyEnableLabel;

  /// No description provided for @personaDailySenderLabel.
  ///
  /// In en, this message translates to:
  /// **'Sender persona'**
  String get personaDailySenderLabel;

  /// No description provided for @personaDailyTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Approximate local time'**
  String get personaDailyTimeLabel;

  /// No description provided for @personaDailyNoEnabledPersona.
  ///
  /// In en, this message translates to:
  /// **'Enable at least one persona to use daily messages.'**
  String get personaDailyNoEnabledPersona;

  /// No description provided for @personaDailyTestButton.
  ///
  /// In en, this message translates to:
  /// **'Test notice'**
  String get personaDailyTestButton;

  /// No description provided for @personaDailyTestSent.
  ///
  /// In en, this message translates to:
  /// **'Test notice sent on the Persona messages channel.'**
  String get personaDailyTestSent;

  /// No description provided for @personaDailyTestBlocked.
  ///
  /// In en, this message translates to:
  /// **'Cannot send test notice while notifications or the channel are blocked.'**
  String get personaDailyTestBlocked;

  /// No description provided for @personaDailyPermissionExplanationTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow persona notifications?'**
  String get personaDailyPermissionExplanationTitle;

  /// No description provided for @personaDailyPermissionExplanationBody.
  ///
  /// In en, this message translates to:
  /// **'Notifications are used only to alert you when your chosen persona sends a daily message. Exact alarm permission is not requested.'**
  String get personaDailyPermissionExplanationBody;

  /// No description provided for @personaDailyPermissionAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get personaDailyPermissionAllow;

  /// No description provided for @personaDailyNotificationsBlocked.
  ///
  /// In en, this message translates to:
  /// **'Android notifications are disabled for this app. Enable them to receive daily persona messages.'**
  String get personaDailyNotificationsBlocked;

  /// No description provided for @personaDailyLastPosted.
  ///
  /// In en, this message translates to:
  /// **'Last notice posted on {date}.'**
  String personaDailyLastPosted(String date);

  /// No description provided for @personaDailySavedNotNotified.
  ///
  /// In en, this message translates to:
  /// **'Message saved in chat on {date}, but Android blocked the notification.'**
  String personaDailySavedNotNotified(String date);

  /// No description provided for @personaDailyNoDeliveryYet.
  ///
  /// In en, this message translates to:
  /// **'No daily message recorded yet.'**
  String get personaDailyNoDeliveryYet;

  /// No description provided for @personaDailyStateOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Routine off'**
  String get personaDailyStateOffTitle;

  /// No description provided for @personaDailyStateOffDesc.
  ///
  /// In en, this message translates to:
  /// **'Test works without turning on the routine.'**
  String get personaDailyStateOffDesc;

  /// No description provided for @personaDailyStateNoPersonaTitle.
  ///
  /// In en, this message translates to:
  /// **'No persona available'**
  String get personaDailyStateNoPersonaTitle;

  /// No description provided for @personaDailyStatePermissionDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Permission denied'**
  String get personaDailyStatePermissionDeniedTitle;

  /// No description provided for @personaDailyStateChannelBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Channel blocked'**
  String get personaDailyStateChannelBlockedTitle;

  /// No description provided for @personaDailyStateChannelBlockedDesc.
  ///
  /// In en, this message translates to:
  /// **'Android blocked notices from {persona}.'**
  String personaDailyStateChannelBlockedDesc(String persona);

  /// No description provided for @personaDailyStateScheduledTitle.
  ///
  /// In en, this message translates to:
  /// **'Next delivery at {time}'**
  String personaDailyStateScheduledTitle(String time);

  /// No description provided for @personaDailyStateScheduledTodayDesc.
  ///
  /// In en, this message translates to:
  /// **'{persona} will write today.'**
  String personaDailyStateScheduledTodayDesc(String persona);

  /// No description provided for @personaDailyStateScheduledTomorrowDesc.
  ///
  /// In en, this message translates to:
  /// **'{persona} will write tomorrow.'**
  String personaDailyStateScheduledTomorrowDesc(String persona);

  /// No description provided for @personaDailyLastMessageLabel.
  ///
  /// In en, this message translates to:
  /// **'Last message'**
  String get personaDailyLastMessageLabel;

  /// No description provided for @personaDailyTestHint.
  ///
  /// In en, this message translates to:
  /// **'The test sends a single notice.'**
  String get personaDailyTestHint;

  /// No description provided for @personaDailyViewChat.
  ///
  /// In en, this message translates to:
  /// **'View chat with {persona}'**
  String personaDailyViewChat(String persona);

  /// No description provided for @personaDailyOpenAndroidSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Android settings'**
  String get personaDailyOpenAndroidSettings;

  /// No description provided for @personaDailyStateUpdatedAnnouncement.
  ///
  /// In en, this message translates to:
  /// **'Delivery status updated: {status}'**
  String personaDailyStateUpdatedAnnouncement(String status);

  /// No description provided for @processingFailed.
  ///
  /// In en, this message translates to:
  /// **'Processing failed'**
  String get processingFailed;

  /// No description provided for @parsingYourRecord.
  ///
  /// In en, this message translates to:
  /// **'Parsing your record...'**
  String get parsingYourRecord;

  /// No description provided for @unableToParseRecord.
  ///
  /// In en, this message translates to:
  /// **'Unable to parse your record.'**
  String get unableToParseRecord;

  /// No description provided for @attachedImageFallbackAlt.
  ///
  /// In en, this message translates to:
  /// **'Attached image'**
  String get attachedImageFallbackAlt;

  /// No description provided for @pauseAnimation.
  ///
  /// In en, this message translates to:
  /// **'Pause animation'**
  String get pauseAnimation;

  /// No description provided for @resumeAnimation.
  ///
  /// In en, this message translates to:
  /// **'Resume animation'**
  String get resumeAnimation;

  /// No description provided for @dismissBannerTooltip.
  ///
  /// In en, this message translates to:
  /// **'Dismiss banner'**
  String get dismissBannerTooltip;

  /// No description provided for @removeImageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get removeImageTooltip;

  /// No description provided for @searchLogsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search logs'**
  String get searchLogsTooltip;

  /// No description provided for @showApiKeyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show API key'**
  String get showApiKeyTooltip;

  /// No description provided for @hideApiKeyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Hide API key'**
  String get hideApiKeyTooltip;

  /// No description provided for @showSecretKeyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show secret key'**
  String get showSecretKeyTooltip;

  /// No description provided for @hideSecretKeyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Hide secret key'**
  String get hideSecretKeyTooltip;

  /// No description provided for @toggleDropdownTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show options'**
  String get toggleDropdownTooltip;

  /// No description provided for @playAudioTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play audio'**
  String get playAudioTooltip;

  /// No description provided for @pauseAudioTooltip.
  ///
  /// In en, this message translates to:
  /// **'Pause audio'**
  String get pauseAudioTooltip;

  /// No description provided for @clearSearchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearchTooltip;

  /// No description provided for @modelFallbackNoProviders.
  ///
  /// In en, this message translates to:
  /// **'No provider configured'**
  String get modelFallbackNoProviders;

  /// No description provided for @modelFallbackPrioritySheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Fallback priority'**
  String get modelFallbackPrioritySheetTitle;

  /// No description provided for @modelFallbackPrioritySheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Drag to set the order in which models are tried if a request fails.'**
  String get modelFallbackPrioritySheetSubtitle;

  /// No description provided for @modelFallbackToggleTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic fallback'**
  String get modelFallbackToggleTitle;

  /// No description provided for @modelFallbackToggleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'If the current provider fails (rate limit, offline, error), try the others automatically.'**
  String get modelFallbackToggleSubtitle;

  /// No description provided for @modelFallbackPriorityOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Fallback priority order'**
  String get modelFallbackPriorityOrderTitle;

  /// No description provided for @knowledgeDirectoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this folder.'**
  String get knowledgeDirectoryLoadFailed;

  /// No description provided for @knowledgeFileLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this file.'**
  String get knowledgeFileLoadFailed;

  /// No description provided for @memoryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load memory.'**
  String get memoryLoadFailed;

  /// No description provided for @tagTreeLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load tags.'**
  String get tagTreeLoadFailed;

  /// No description provided for @savedViewsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved views.'**
  String get savedViewsLoadFailed;

  /// No description provided for @topicsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load topics.'**
  String get topicsLoadFailed;

  /// No description provided for @glossaryLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the glossary.'**
  String get glossaryLoadFailed;

  /// No description provided for @reportRevisionsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load revision history.'**
  String get reportRevisionsLoadFailed;

  /// No description provided for @locationSearchSemanticLabel.
  ///
  /// In en, this message translates to:
  /// **'Search location'**
  String get locationSearchSemanticLabel;

  /// No description provided for @locationSearchLoading.
  ///
  /// In en, this message translates to:
  /// **'Searching places...'**
  String get locationSearchLoading;

  /// No description provided for @locationSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No places found for this search.'**
  String get locationSearchEmpty;

  /// No description provided for @locationSearchError.
  ///
  /// In en, this message translates to:
  /// **'Could not search places. Check your connection and try again.'**
  String get locationSearchError;

  /// No description provided for @clearSearchAction.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearSearchAction;

  /// No description provided for @personaWeeklyMetricsTitle.
  ///
  /// In en, this message translates to:
  /// **'Weekly Persona Metrics'**
  String get personaWeeklyMetricsTitle;

  /// No description provided for @personaWeeklyMetricsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'7-day local baseline for persona reach, relevance, and reminders'**
  String get personaWeeklyMetricsSubtitle;

  /// No description provided for @personaWeeklyMetricsCopyMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Copy Markdown'**
  String get personaWeeklyMetricsCopyMarkdown;

  /// No description provided for @personaWeeklyMetricsShareMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get personaWeeklyMetricsShareMarkdown;

  /// No description provided for @personaWeeklyMetricsCopiedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Weekly metrics Markdown copied to clipboard.'**
  String get personaWeeklyMetricsCopiedSnackbar;

  /// No description provided for @personaWeeklyMetricsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load weekly persona metrics.'**
  String get personaWeeklyMetricsLoadError;

  /// No description provided for @personaWeeklyMetricsPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'100% local baseline. Exports contain aggregated counts only — zero note contents or chat text.'**
  String get personaWeeklyMetricsPrivacyNote;

  /// No description provided for @personaWeeklyMetricsPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period: {start} to {end} ({days} days)'**
  String personaWeeklyMetricsPeriod(String start, String end, int days);

  /// No description provided for @personaWeeklyMetricsStatusInsufficient.
  ///
  /// In en, this message translates to:
  /// **'Insufficient data'**
  String get personaWeeklyMetricsStatusInsufficient;

  /// No description provided for @personaWeeklyMetricsStatusEstablishing.
  ///
  /// In en, this message translates to:
  /// **'Establishing baseline'**
  String get personaWeeklyMetricsStatusEstablishing;

  /// No description provided for @personaWeeklyMetricsStatusEstablished.
  ///
  /// In en, this message translates to:
  /// **'Baseline established'**
  String get personaWeeklyMetricsStatusEstablished;

  /// No description provided for @personaWeeklyMetricsBaselineNote.
  ///
  /// In en, this message translates to:
  /// **'Collecting local baseline samples — no hardcoded targets yet.'**
  String get personaWeeklyMetricsBaselineNote;

  /// No description provided for @personaWeeklyMetricsSamplesSummary.
  ///
  /// In en, this message translates to:
  /// **'Samples: {deliveries} deliveries ({nudges} contextual, {greetings} greetings) · {relevance} relevance · {reminders} reminders ({taps} taps) · {feedback} feedback'**
  String personaWeeklyMetricsSamplesSummary(int deliveries, int nudges,
      int greetings, int relevance, int reminders, int taps, int feedback);

  /// No description provided for @personaWeeklyMetricsSectionDailyReach.
  ///
  /// In en, this message translates to:
  /// **'1. Daily Reach'**
  String get personaWeeklyMetricsSectionDailyReach;

  /// No description provided for @personaWeeklyMetricsAndroidDeliveryDays.
  ///
  /// In en, this message translates to:
  /// **'Android delivery days'**
  String get personaWeeklyMetricsAndroidDeliveryDays;

  /// No description provided for @personaWeeklyMetricsBackgroundDeliveryDays.
  ///
  /// In en, this message translates to:
  /// **'Background/lock-screen delivery days'**
  String get personaWeeklyMetricsBackgroundDeliveryDays;

  /// No description provided for @personaWeeklyMetricsDaysWithContextualNudge.
  ///
  /// In en, this message translates to:
  /// **'Days with contextual nudge'**
  String get personaWeeklyMetricsDaysWithContextualNudge;

  /// No description provided for @personaWeeklyMetricsDaysWithDailyGreeting.
  ///
  /// In en, this message translates to:
  /// **'Days with daily greeting'**
  String get personaWeeklyMetricsDaysWithDailyGreeting;

  /// No description provided for @personaWeeklyMetricsSectionMeaningfulReturn.
  ///
  /// In en, this message translates to:
  /// **'2. Meaningful Return Rate'**
  String get personaWeeklyMetricsSectionMeaningfulReturn;

  /// No description provided for @personaWeeklyMetricsExcludesOpenOnly.
  ///
  /// In en, this message translates to:
  /// **'Excludes notification open-only taps'**
  String get personaWeeklyMetricsExcludesOpenOnly;

  /// No description provided for @personaWeeklyMetricsContextualNudge.
  ///
  /// In en, this message translates to:
  /// **'Contextual nudge'**
  String get personaWeeklyMetricsContextualNudge;

  /// No description provided for @personaWeeklyMetricsDailyGreeting.
  ///
  /// In en, this message translates to:
  /// **'Daily greeting'**
  String get personaWeeklyMetricsDailyGreeting;

  /// No description provided for @personaWeeklyMetricsOverall.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get personaWeeklyMetricsOverall;

  /// No description provided for @personaWeeklyMetricsOpensSummary.
  ///
  /// In en, this message translates to:
  /// **'opens: {opens} ({rate})'**
  String personaWeeklyMetricsOpensSummary(int opens, String rate);

  /// No description provided for @personaWeeklyMetricsSectionContextRelevance.
  ///
  /// In en, this message translates to:
  /// **'3. Context Relevance'**
  String get personaWeeklyMetricsSectionContextRelevance;

  /// No description provided for @personaWeeklyMetricsContextRelevanceBreakdown.
  ///
  /// In en, this message translates to:
  /// **'right target: {rightTarget}/{total} · clear why-now: {clearWhyNow}/{total}'**
  String personaWeeklyMetricsContextRelevanceBreakdown(
      int rightTarget, int clearWhyNow, int total);

  /// No description provided for @personaWeeklyMetricsNoRelevanceSamples.
  ///
  /// In en, this message translates to:
  /// **'No relevance samples yet. Rate proactive persona messages in chat.'**
  String get personaWeeklyMetricsNoRelevanceSamples;

  /// No description provided for @personaWeeklyMetricsSectionReminderReliability.
  ///
  /// In en, this message translates to:
  /// **'4. Reminder Reliability'**
  String get personaWeeklyMetricsSectionReminderReliability;

  /// No description provided for @personaWeeklyMetricsOnTime.
  ///
  /// In en, this message translates to:
  /// **'On-time delivery'**
  String get personaWeeklyMetricsOnTime;

  /// No description provided for @personaWeeklyMetricsReminderBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Late: {late} · Missed: {missed} · Duplicate: {duplicate}'**
  String personaWeeklyMetricsReminderBreakdown(
      int late, int missed, int duplicate);

  /// No description provided for @personaWeeklyMetricsCorrectTargetOpen.
  ///
  /// In en, this message translates to:
  /// **'Correct target open rate'**
  String get personaWeeklyMetricsCorrectTargetOpen;

  /// No description provided for @personaWeeklyMetricsSectionFeedbackAdaptation.
  ///
  /// In en, this message translates to:
  /// **'5. Feedback Adaptation'**
  String get personaWeeklyMetricsSectionFeedbackAdaptation;

  /// No description provided for @personaWeeklyMetricsOverallHonored.
  ///
  /// In en, this message translates to:
  /// **'Overall honored'**
  String get personaWeeklyMetricsOverallHonored;

  /// No description provided for @personaWeeklyMetricsDirectiveSnooze.
  ///
  /// In en, this message translates to:
  /// **'Snooze'**
  String get personaWeeklyMetricsDirectiveSnooze;

  /// No description provided for @personaWeeklyMetricsDirectiveDismissal.
  ///
  /// In en, this message translates to:
  /// **'Dismissal'**
  String get personaWeeklyMetricsDirectiveDismissal;

  /// No description provided for @personaWeeklyMetricsDirectivePreferenceChange.
  ///
  /// In en, this message translates to:
  /// **'Preference change'**
  String get personaWeeklyMetricsDirectivePreferenceChange;

  /// No description provided for @personaWeeklyMetricsNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'n/a'**
  String get personaWeeklyMetricsNotAvailable;

  /// No description provided for @personaWeeklyMetricsRefreshError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh metrics — showing last loaded report.'**
  String get personaWeeklyMetricsRefreshError;

  /// No description provided for @personaWeeklyMetricsCopyError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy Markdown summary.'**
  String get personaWeeklyMetricsCopyError;

  /// No description provided for @personaWeeklyMetricsShareError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t share Markdown summary.'**
  String get personaWeeklyMetricsShareError;

  /// No description provided for @personaRelevanceRelevant.
  ///
  /// In en, this message translates to:
  /// **'Relevant'**
  String get personaRelevanceRelevant;

  /// No description provided for @personaRelevanceOffTarget.
  ///
  /// In en, this message translates to:
  /// **'Off-target'**
  String get personaRelevanceOffTarget;

  /// No description provided for @personaRelevanceClearWhyNow.
  ///
  /// In en, this message translates to:
  /// **'Clear why-now'**
  String get personaRelevanceClearWhyNow;

  /// No description provided for @personaRelevanceDismissTooltip.
  ///
  /// In en, this message translates to:
  /// **'Dismiss feedback prompt'**
  String get personaRelevanceDismissTooltip;

  /// No description provided for @personaRelevanceSavedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Relevance feedback saved locally.'**
  String get personaRelevanceSavedSnackbar;

  /// No description provided for @personaRelevanceSaveErrorSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save relevance feedback. Please try again.'**
  String get personaRelevanceSaveErrorSnackbar;

  /// No description provided for @horizonteTodayNextTask.
  ///
  /// In en, this message translates to:
  /// **'Next task'**
  String get horizonteTodayNextTask;

  /// No description provided for @horizonteTodayCaptureAction.
  ///
  /// In en, this message translates to:
  /// **'Capture'**
  String get horizonteTodayCaptureAction;

  /// No description provided for @horizonteTodayLastLightExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore daylight'**
  String get horizonteTodayLastLightExplore;

  /// No description provided for @horizonteActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Current activity'**
  String get horizonteActivityTitle;

  /// No description provided for @horizonteActivityIdleTitle.
  ///
  /// In en, this message translates to:
  /// **'All quiet right now'**
  String get horizonteActivityIdleTitle;

  /// No description provided for @horizonteActivityIdleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'No activity running on this device.'**
  String get horizonteActivityIdleSubtitle;

  /// No description provided for @horizonteActivityPausedTitle.
  ///
  /// In en, this message translates to:
  /// **'Processing paused'**
  String get horizonteActivityPausedTitle;

  /// No description provided for @horizonteActivityPausedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your content is saved on this device.'**
  String get horizonteActivityPausedSubtitle;

  /// No description provided for @horizonteActivityResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get horizonteActivityResume;

  /// No description provided for @horizonteActivityStop.
  ///
  /// In en, this message translates to:
  /// **'Stop activity'**
  String get horizonteActivityStop;

  /// No description provided for @horizonteCaptureTitle.
  ///
  /// In en, this message translates to:
  /// **'What do you want to save?'**
  String get horizonteCaptureTitle;

  /// No description provided for @horizonteCaptureWriteNote.
  ///
  /// In en, this message translates to:
  /// **'Write a note'**
  String get horizonteCaptureWriteNote;

  /// No description provided for @horizonteCaptureRecordAudio.
  ///
  /// In en, this message translates to:
  /// **'Record audio'**
  String get horizonteCaptureRecordAudio;

  /// No description provided for @horizonteCaptureCreateTask.
  ///
  /// In en, this message translates to:
  /// **'Create task'**
  String get horizonteCaptureCreateTask;

  /// No description provided for @horizonteCaptureDraftPreserved.
  ///
  /// In en, this message translates to:
  /// **'Draft preserved'**
  String get horizonteCaptureDraftPreserved;

  /// No description provided for @horizonteCaptureDraftSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Come back to continue'**
  String get horizonteCaptureDraftSubtitle;

  /// No description provided for @horizonteDrawerGroupLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get horizonteDrawerGroupLibrary;

  /// No description provided for @horizonteDrawerGroupIntelligence.
  ///
  /// In en, this message translates to:
  /// **'Intelligence'**
  String get horizonteDrawerGroupIntelligence;

  /// No description provided for @horizonteDrawerGroupAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get horizonteDrawerGroupAccount;

  /// No description provided for @horizonteShortcutsListTitle.
  ///
  /// In en, this message translates to:
  /// **'Quick access'**
  String get horizonteShortcutsListTitle;

  /// No description provided for @horizonteShortcutsViewAsList.
  ///
  /// In en, this message translates to:
  /// **'View as list'**
  String get horizonteShortcutsViewAsList;

  /// No description provided for @horizonteSetupHeadline.
  ///
  /// In en, this message translates to:
  /// **'Start with your journal'**
  String get horizonteSetupHeadline;

  /// No description provided for @horizonteSetupLocalHint.
  ///
  /// In en, this message translates to:
  /// **'Use on this phone only · connect PC later'**
  String get horizonteSetupLocalHint;

  /// No description provided for @horizonteLanguageApply.
  ///
  /// In en, this message translates to:
  /// **'Apply language'**
  String get horizonteLanguageApply;

  /// No description provided for @horizonteLanguagePreviewLabel.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get horizonteLanguagePreviewLabel;

  /// No description provided for @speechModelWifiWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi to avoid using mobile data. Turn off \"Download on Wi-Fi only\" to download now.'**
  String get speechModelWifiWaiting;

  /// No description provided for @horizonteVoiceCaptureTitle.
  ///
  /// In en, this message translates to:
  /// **'Record note'**
  String get horizonteVoiceCaptureTitle;

  /// No description provided for @horizonteVoiceReviewHint.
  ///
  /// In en, this message translates to:
  /// **'Review and edit the transcript before sending.'**
  String get horizonteVoiceReviewHint;

  /// No description provided for @horizonteVoiceContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue to review'**
  String get horizonteVoiceContinue;

  /// No description provided for @horizonteVoiceTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Record again'**
  String get horizonteVoiceTryAgain;

  /// No description provided for @horizonteVoiceInterruptedInBackground.
  ///
  /// In en, this message translates to:
  /// **'Recording stopped because the app went to the background. Record again when ready.'**
  String get horizonteVoiceInterruptedInBackground;

  /// No description provided for @globalSearchCardOnlyFiltersHint.
  ///
  /// In en, this message translates to:
  /// **'Media and tag filters show journal cards only.'**
  String get globalSearchCardOnlyFiltersHint;

  /// No description provided for @horizonteActivityPause.
  ///
  /// In en, this message translates to:
  /// **'Pause recording'**
  String get horizonteActivityPause;

  /// No description provided for @horizonteActivityActiveCount.
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String horizonteActivityActiveCount(int count);

  /// No description provided for @horizonteActivityBatchProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} completed'**
  String horizonteActivityBatchProgress(int done, int total);

  /// No description provided for @journalingStatsTitle.
  ///
  /// In en, this message translates to:
  /// **'Journaling Stats'**
  String get journalingStatsTitle;

  /// No description provided for @journalingStatsRange7d.
  ///
  /// In en, this message translates to:
  /// **'7 days'**
  String get journalingStatsRange7d;

  /// No description provided for @journalingStatsRange30d.
  ///
  /// In en, this message translates to:
  /// **'30 days'**
  String get journalingStatsRange30d;

  /// No description provided for @journalingStatsRange90d.
  ///
  /// In en, this message translates to:
  /// **'90 days'**
  String get journalingStatsRange90d;

  /// No description provided for @journalingStatsCurrentStreak.
  ///
  /// In en, this message translates to:
  /// **'Current streak'**
  String get journalingStatsCurrentStreak;

  /// No description provided for @journalingStatsActiveDays.
  ///
  /// In en, this message translates to:
  /// **'Active days'**
  String get journalingStatsActiveDays;

  /// No description provided for @journalingStatsTotalEntries.
  ///
  /// In en, this message translates to:
  /// **'Total entries'**
  String get journalingStatsTotalEntries;

  /// No description provided for @journalingStatsTotalWords.
  ///
  /// In en, this message translates to:
  /// **'Total words'**
  String get journalingStatsTotalWords;

  /// No description provided for @journalingStatsDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String journalingStatsDaysCount(int count);

  /// No description provided for @journalingStatsFirstDayNote.
  ///
  /// In en, this message translates to:
  /// **'A calm start — your first day in this window is recorded.'**
  String get journalingStatsFirstDayNote;

  /// No description provided for @journalingStatsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'No journal entries in this period yet. When you write, your pace and habits will appear here quietly.'**
  String get journalingStatsEmptyMessage;

  /// No description provided for @journalingStatsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your journaling stats right now.'**
  String get journalingStatsLoadError;

  /// No description provided for @journalingStatsRefreshError.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh your journaling stats. Showing previously loaded data.'**
  String get journalingStatsRefreshError;

  /// No description provided for @journalingStatsActivitySection.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get journalingStatsActivitySection;

  /// No description provided for @journalingStatsActivityDailySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Entries per day'**
  String get journalingStatsActivityDailySubtitle;

  /// No description provided for @journalingStatsActivityWeeklySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Entries per week'**
  String get journalingStatsActivityWeeklySubtitle;

  /// No description provided for @journalingStatsActivityChartDailySemantics.
  ///
  /// In en, this message translates to:
  /// **'Activity chart from {startDate} to {endDate}. {activeCount} of {totalCount} active days, peak of {peakCount} {peakCount, plural, =1{entry} other{entries}} in a day.'**
  String journalingStatsActivityChartDailySemantics(String startDate,
      String endDate, int activeCount, int totalCount, int peakCount);

  /// No description provided for @journalingStatsActivityChartWeeklySemantics.
  ///
  /// In en, this message translates to:
  /// **'Activity chart from {startDate} to {endDate}. {activeCount} of {totalCount} active weeks, peak of {peakCount} {peakCount, plural, =1{entry} other{entries}} in a week.'**
  String journalingStatsActivityChartWeeklySemantics(String startDate,
      String endDate, int activeCount, int totalCount, int peakCount);

  /// No description provided for @journalingStatsSourcesSection.
  ///
  /// In en, this message translates to:
  /// **'Entry formats'**
  String get journalingStatsSourcesSection;

  /// No description provided for @journalingStatsSourceText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get journalingStatsSourceText;

  /// No description provided for @journalingStatsSourceImages.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get journalingStatsSourceImages;

  /// No description provided for @journalingStatsSourceAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get journalingStatsSourceAudio;

  /// No description provided for @journalingStatsTopTagsSection.
  ///
  /// In en, this message translates to:
  /// **'Top tags'**
  String get journalingStatsTopTagsSection;

  /// No description provided for @journalingStatsNoTags.
  ///
  /// In en, this message translates to:
  /// **'Tags you add to entries will appear here.'**
  String get journalingStatsNoTags;

  /// No description provided for @calendarStatsStreakLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1-day streak} other{{count}-day streak}}'**
  String calendarStatsStreakLabel(int count);

  /// No description provided for @calendarStatsActiveMonthLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 active day this month} other{{count} active days this month}}'**
  String calendarStatsActiveMonthLabel(int count);

  /// No description provided for @calendarStatsEmptySummary.
  ///
  /// In en, this message translates to:
  /// **'Start a quiet streak — view journaling stats'**
  String get calendarStatsEmptySummary;

  /// No description provided for @calendarStatsOpenTooltip.
  ///
  /// In en, this message translates to:
  /// **'Open Journaling Stats'**
  String get calendarStatsOpenTooltip;

  /// No description provided for @calendarStatsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading journaling stats...'**
  String get calendarStatsLoading;

  /// No description provided for @calendarStatsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load journaling stats'**
  String get calendarStatsLoadError;

  /// No description provided for @calendarMonthLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load entries for this month.'**
  String get calendarMonthLoadError;

  /// No description provided for @journalMapTitle.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get journalMapTitle;

  /// No description provided for @journalMapEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No geotagged memories yet'**
  String get journalMapEmptyTitle;

  /// No description provided for @journalMapEmptyDescription.
  ///
  /// In en, this message translates to:
  /// **'Open any entry and add a location to see your memories pinned on the map.'**
  String get journalMapEmptyDescription;

  /// No description provided for @journalMapLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load map locations right now.'**
  String get journalMapLoadError;

  /// No description provided for @journalMapEntriesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry} other{{count} entries}}'**
  String journalMapEntriesCount(int count);

  /// No description provided for @journalMapPlacesSummary.
  ///
  /// In en, this message translates to:
  /// **'{entryCount, plural, =1{1 memory} other{{entryCount} memories}} · {placeCount, plural, =1{1 place} other{{placeCount} places}}'**
  String journalMapPlacesSummary(int entryCount, int placeCount);

  /// No description provided for @journalMapFitAllTooltip.
  ///
  /// In en, this message translates to:
  /// **'Show all pins'**
  String get journalMapFitAllTooltip;

  /// No description provided for @journalMapRefreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh map'**
  String get journalMapRefreshTooltip;

  /// No description provided for @journalMapOfflineTilesNotice.
  ///
  /// In en, this message translates to:
  /// **'Map tiles unavailable offline. Your pins still work.'**
  String get journalMapOfflineTilesNotice;

  /// No description provided for @journalMapUnknownPlace.
  ///
  /// In en, this message translates to:
  /// **'Pinned location'**
  String get journalMapUnknownPlace;

  /// No description provided for @journalMapUntitledEntry.
  ///
  /// In en, this message translates to:
  /// **'Untitled entry'**
  String get journalMapUntitledEntry;

  /// No description provided for @journalMapPinSemanticLabel.
  ///
  /// In en, this message translates to:
  /// **'{place}, {count, plural, =1{1 entry} other{{count} entries}}'**
  String journalMapPinSemanticLabel(String place, int count);

  /// No description provided for @journalReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily journaling reminder'**
  String get journalReminderTitle;

  /// No description provided for @journalReminderDescription.
  ///
  /// In en, this message translates to:
  /// **'Schedule a local notification to open a new journal entry'**
  String get journalReminderDescription;

  /// No description provided for @journalReminderEnableLabel.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder'**
  String get journalReminderEnableLabel;

  /// No description provided for @journalReminderEnableSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send a local reminder on selected days'**
  String get journalReminderEnableSubtitle;

  /// No description provided for @journalReminderTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Reminder time'**
  String get journalReminderTimeLabel;

  /// No description provided for @journalReminderDaysLabel.
  ///
  /// In en, this message translates to:
  /// **'Repeat on'**
  String get journalReminderDaysLabel;

  /// No description provided for @journalReminderCustomPromptLabel.
  ///
  /// In en, this message translates to:
  /// **'Custom prompt (optional)'**
  String get journalReminderCustomPromptLabel;

  /// No description provided for @journalReminderCustomPromptHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. What stood out today?'**
  String get journalReminderCustomPromptHint;

  /// No description provided for @journalReminderChannelName.
  ///
  /// In en, this message translates to:
  /// **'Daily journaling reminders'**
  String get journalReminderChannelName;

  /// No description provided for @journalReminderChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Scheduled local reminders to write a journal entry'**
  String get journalReminderChannelDescription;

  /// No description provided for @journalReminderDefaultNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Time to journal'**
  String get journalReminderDefaultNotificationTitle;

  /// No description provided for @journalReminderDefaultNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'Take a minute to capture a thought or memory.'**
  String get journalReminderDefaultNotificationBody;

  /// No description provided for @journalReminderPermissionBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications are disabled'**
  String get journalReminderPermissionBlockedTitle;

  /// No description provided for @journalReminderPermissionBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications so your daily journaling reminder can be delivered.'**
  String get journalReminderPermissionBlockedBody;

  /// No description provided for @journalReminderRequestPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get journalReminderRequestPermission;

  /// No description provided for @journalReminderOpenSystemSettings.
  ///
  /// In en, this message translates to:
  /// **'System settings'**
  String get journalReminderOpenSystemSettings;

  /// No description provided for @journalReminderWeekdayMon.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get journalReminderWeekdayMon;

  /// No description provided for @journalReminderWeekdayTue.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get journalReminderWeekdayTue;

  /// No description provided for @journalReminderWeekdayWed.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get journalReminderWeekdayWed;

  /// No description provided for @journalReminderWeekdayThu.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get journalReminderWeekdayThu;

  /// No description provided for @journalReminderWeekdayFri.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get journalReminderWeekdayFri;

  /// No description provided for @journalReminderWeekdaySat.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get journalReminderWeekdaySat;

  /// No description provided for @journalReminderWeekdaySun.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get journalReminderWeekdaySun;

  /// No description provided for @journalReminderScheduleSaved.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder updated.'**
  String get journalReminderScheduleSaved;

  /// No description provided for @journalReminderScheduleError.
  ///
  /// In en, this message translates to:
  /// **'Could not update the reminder schedule.'**
  String get journalReminderScheduleError;

  /// No description provided for @journalReminderLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load reminder settings.'**
  String get journalReminderLoadError;

  /// No description provided for @journalReminderMinOneDaySelected.
  ///
  /// In en, this message translates to:
  /// **'Select at least one day, or turn off the daily reminder above.'**
  String get journalReminderMinOneDaySelected;

  /// No description provided for @loadingStoredBackups.
  ///
  /// In en, this message translates to:
  /// **'Loading stored backups...'**
  String get loadingStoredBackups;

  /// No description provided for @storedBackupsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load stored backups.'**
  String get storedBackupsLoadError;

  /// No description provided for @estimatedSizeLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not calculate backup size.'**
  String get estimatedSizeLoadError;

  /// No description provided for @backupLocationLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not read backup location.'**
  String get backupLocationLoadError;

  /// No description provided for @writingTemplatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Writing templates'**
  String get writingTemplatesTitle;

  /// No description provided for @writingTemplatesDescription.
  ///
  /// In en, this message translates to:
  /// **'Create and manage reusable note templates for quick capture.'**
  String get writingTemplatesDescription;

  /// No description provided for @writingTemplatesManage.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get writingTemplatesManage;

  /// No description provided for @writingTemplatesNew.
  ///
  /// In en, this message translates to:
  /// **'New template'**
  String get writingTemplatesNew;

  /// No description provided for @writingTemplatesEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit template'**
  String get writingTemplatesEdit;

  /// No description provided for @writingTemplatesDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete template'**
  String get writingTemplatesDelete;

  /// No description provided for @writingTemplatesBuiltInSection.
  ///
  /// In en, this message translates to:
  /// **'Built-in templates'**
  String get writingTemplatesBuiltInSection;

  /// No description provided for @writingTemplatesCustomSection.
  ///
  /// In en, this message translates to:
  /// **'Your templates'**
  String get writingTemplatesCustomSection;

  /// No description provided for @writingTemplatesBuiltInBadge.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get writingTemplatesBuiltInBadge;

  /// No description provided for @writingTemplatesEmptyCustom.
  ///
  /// In en, this message translates to:
  /// **'No custom templates yet. Create one to reuse your own prompts.'**
  String get writingTemplatesEmptyCustom;

  /// No description provided for @writingTemplateTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Template name'**
  String get writingTemplateTitleLabel;

  /// No description provided for @writingTemplateTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 1:1 Notes or End-of-Day Review'**
  String get writingTemplateTitleHint;

  /// No description provided for @writingTemplateBodyLabel.
  ///
  /// In en, this message translates to:
  /// **'Template content (Markdown)'**
  String get writingTemplateBodyLabel;

  /// No description provided for @writingTemplateBodyHint.
  ///
  /// In en, this message translates to:
  /// **'## Highlights\n- \n\n## Next steps\n- '**
  String get writingTemplateBodyHint;

  /// No description provided for @writingTemplateValidationEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter both a template name and content.'**
  String get writingTemplateValidationEmpty;

  /// No description provided for @writingTemplateDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete template?'**
  String get writingTemplateDeleteConfirmTitle;

  /// No description provided for @writingTemplateDeleteConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This custom template will be permanently removed.'**
  String get writingTemplateDeleteConfirmMessage;

  /// No description provided for @writingTemplateDiscardConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get writingTemplateDiscardConfirmTitle;

  /// No description provided for @writingTemplateDiscardConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved edits to this template. Discard them?'**
  String get writingTemplateDiscardConfirmMessage;

  /// No description provided for @writingTemplateApplyTitle.
  ///
  /// In en, this message translates to:
  /// **'Apply template?'**
  String get writingTemplateApplyTitle;

  /// No description provided for @writingTemplateApplyMessage.
  ///
  /// In en, this message translates to:
  /// **'You already have text in this note. Append the template below your draft or replace it?'**
  String get writingTemplateApplyMessage;

  /// No description provided for @writingTemplateAppend.
  ///
  /// In en, this message translates to:
  /// **'Append'**
  String get writingTemplateAppend;

  /// No description provided for @writingTemplateReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get writingTemplateReplace;

  /// No description provided for @writingTemplateMorningCheckInTitle.
  ///
  /// In en, this message translates to:
  /// **'Morning Check-In'**
  String get writingTemplateMorningCheckInTitle;

  /// No description provided for @writingTemplateDailyGratitudeTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Gratitude'**
  String get writingTemplateDailyGratitudeTitle;

  /// No description provided for @writingTemplateWeeklyReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Weekly Review'**
  String get writingTemplateWeeklyReviewTitle;

  /// No description provided for @writingTemplateMeetingNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Meeting Notes'**
  String get writingTemplateMeetingNotesTitle;

  /// No description provided for @lumenNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Lumen notes'**
  String get lumenNotesTitle;

  /// No description provided for @lumenNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Lumen note'**
  String get lumenNoteTitle;

  /// No description provided for @lumenNotesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load notes.'**
  String get lumenNotesLoadFailed;

  /// No description provided for @lumenNotesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No Lumen notes synced yet.'**
  String get lumenNotesEmpty;

  /// No description provided for @lumenNoteUntitled.
  ///
  /// In en, this message translates to:
  /// **'Untitled'**
  String get lumenNoteUntitled;

  /// No description provided for @lumenNoteSummarySection.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get lumenNoteSummarySection;

  /// No description provided for @lumenNoteKeyPointsSection.
  ///
  /// In en, this message translates to:
  /// **'Key points'**
  String get lumenNoteKeyPointsSection;

  /// No description provided for @lumenNoteActionsSection.
  ///
  /// In en, this message translates to:
  /// **'Actions (read-only)'**
  String get lumenNoteActionsSection;

  /// No description provided for @lumenNoteTranscriptSection.
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get lumenNoteTranscriptSection;

  /// No description provided for @lumenNoteCommentsSection.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get lumenNoteCommentsSection;

  /// No description provided for @lumenNoteNoComments.
  ///
  /// In en, this message translates to:
  /// **'No comments yet.'**
  String get lumenNoteNoComments;

  /// No description provided for @lumenNoteReplyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String lumenNoteReplyingTo(String name);

  /// No description provided for @lumenNoteCancelReply.
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get lumenNoteCancelReply;

  /// No description provided for @lumenNoteReplyHint.
  ///
  /// In en, this message translates to:
  /// **'Write a reply...'**
  String get lumenNoteReplyHint;

  /// No description provided for @lumenNoteSendReply.
  ///
  /// In en, this message translates to:
  /// **'Send reply'**
  String get lumenNoteSendReply;

  /// No description provided for @lumenNoteAuthorYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get lumenNoteAuthorYou;

  /// No description provided for @lumenNoteAuthorPersona.
  ///
  /// In en, this message translates to:
  /// **'Persona'**
  String get lumenNoteAuthorPersona;

  /// No description provided for @lumenNoteReplyAction.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get lumenNoteReplyAction;

  /// No description provided for @lumenNoteReplyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the reply. Try again.'**
  String get lumenNoteReplyFailed;

  /// No description provided for @lumenNoteDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the comment. Try again.'**
  String get lumenNoteDeleteFailed;

  /// No description provided for @lumenNotesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading Lumen notes'**
  String get lumenNotesLoading;

  /// No description provided for @lumenNotesSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not sync with Lumen. Showing the notes saved on this phone.'**
  String get lumenNotesSyncFailed;

  /// No description provided for @lumenNoteTodoDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get lumenNoteTodoDone;

  /// No description provided for @lumenNoteTodoOpen.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get lumenNoteTodoOpen;

  /// No description provided for @lumenNoteDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete comment?'**
  String get lumenNoteDeleteConfirmTitle;

  /// No description provided for @lumenNoteDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This comment will be removed from the note.'**
  String get lumenNoteDeleteConfirmBody;

  /// No description provided for @lumenNoteDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get lumenNoteDeleteAction;

  /// No description provided for @lumenNoteDeleteComment.
  ///
  /// In en, this message translates to:
  /// **'Delete comment'**
  String get lumenNoteDeleteComment;

  /// No description provided for @lumenNotesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search Lumen notes...'**
  String get lumenNotesSearchHint;

  /// No description provided for @lumenNotesSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get lumenNotesSearchClear;

  /// No description provided for @lumenNotesFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get lumenNotesFilterAll;

  /// No description provided for @lumenNotesSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No Lumen notes match your search.'**
  String get lumenNotesSearchEmpty;

  /// No description provided for @lumenNotesClearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get lumenNotesClearFilters;

  /// No description provided for @lumenNoteCopyMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Copy note'**
  String get lumenNoteCopyMarkdown;

  /// No description provided for @lumenNoteCopied.
  ///
  /// In en, this message translates to:
  /// **'Note copied to clipboard.'**
  String get lumenNoteCopied;

  /// No description provided for @lumenNoteCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy the note.'**
  String get lumenNoteCopyFailed;

  /// No description provided for @lumenNoteShareMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Share note'**
  String get lumenNoteShareMarkdown;

  /// No description provided for @lumenNoteShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not share the note.'**
  String get lumenNoteShareFailed;

  /// No description provided for @lumenNoteCommentsLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading comments...'**
  String get lumenNoteCommentsLoading;

  /// No description provided for @lumenNoteCommentsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load comments.'**
  String get lumenNoteCommentsLoadFailed;

  /// No description provided for @lumenNoteDiscardReplyTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard reply?'**
  String get lumenNoteDiscardReplyTitle;

  /// No description provided for @lumenNoteDiscardReplyBody.
  ///
  /// In en, this message translates to:
  /// **'Your unsaved reply will be lost.'**
  String get lumenNoteDiscardReplyBody;

  /// No description provided for @lumenNoteDiscardReplyAction.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get lumenNoteDiscardReplyAction;

  /// No description provided for @lumenNoteKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get lumenNoteKeepEditing;

  /// No description provided for @todoShortcutsLumenUniqueTimesWarning.
  ///
  /// In en, this message translates to:
  /// **'Shortcuts only sync with Lumen with 3 different times'**
  String get todoShortcutsLumenUniqueTimesWarning;

  /// No description provided for @chatReplyingTo.
  ///
  /// In en, this message translates to:
  /// **'Replying to {name}'**
  String chatReplyingTo(String name);

  /// No description provided for @chatReplyingToSemantics.
  ///
  /// In en, this message translates to:
  /// **'{speaker} replying to {target}'**
  String chatReplyingToSemantics(String speaker, String target);

  /// No description provided for @discussionInProgress.
  ///
  /// In en, this message translates to:
  /// **'Personas are replying…'**
  String get discussionInProgress;

  /// No description provided for @discussionStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get discussionStop;

  /// No description provided for @discussionStopSemantics.
  ///
  /// In en, this message translates to:
  /// **'Stop persona discussion'**
  String get discussionStopSemantics;

  /// No description provided for @discussionHearAnotherView.
  ///
  /// In en, this message translates to:
  /// **'Hear another point of view'**
  String get discussionHearAnotherView;

  /// No description provided for @personaDiscussionSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Persona discussion'**
  String get personaDiscussionSettingTitle;

  /// No description provided for @personaDiscussionTokensNote.
  ///
  /// In en, this message translates to:
  /// **'Extra turns use more tokens.'**
  String get personaDiscussionTokensNote;

  /// No description provided for @personaDiscussionOptionSingle.
  ///
  /// In en, this message translates to:
  /// **'One call per message'**
  String get personaDiscussionOptionSingle;

  /// No description provided for @personaDiscussionOptionExtra.
  ///
  /// In en, this message translates to:
  /// **'Up to {count} {count, plural, =1{extra turn} other{extra turns}}'**
  String personaDiscussionOptionExtra(int count);

  /// No description provided for @personaVoicePilotTitle.
  ///
  /// In en, this message translates to:
  /// **'Persona voices pilot'**
  String get personaVoicePilotTitle;

  /// No description provided for @personaVoicePilotDescription.
  ///
  /// In en, this message translates to:
  /// **'Applies the direct tone to the 5 pilot personas. You can revert this at any time.'**
  String get personaVoicePilotDescription;

  /// No description provided for @conversationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get conversationsTitle;

  /// No description provided for @conversationsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search conversations'**
  String get conversationsSearch;

  /// No description provided for @conversationsNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No conversation matches this search.'**
  String get conversationsNoMatch;

  /// No description provided for @conversationsNew.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get conversationsNew;

  /// No description provided for @conversationsReadOnly.
  ///
  /// In en, this message translates to:
  /// **'read-only'**
  String get conversationsReadOnly;

  /// No description provided for @conversationDeleted.
  ///
  /// In en, this message translates to:
  /// **'Conversation deleted'**
  String get conversationDeleted;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;

  /// No description provided for @undoAction.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undoAction;

  /// No description provided for @conversationsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Your conversations couldn\'t be opened now.'**
  String get conversationsLoadFailed;

  /// No description provided for @chatEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'What do you want to think about?'**
  String get chatEmptyTitle;

  /// No description provided for @chatEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'I can read your journal, tasks and memory.'**
  String get chatEmptyBody;

  /// No description provided for @chatStarterOverdue.
  ///
  /// In en, this message translates to:
  /// **'Which overdue tasks should I sort out first?'**
  String get chatStarterOverdue;

  /// No description provided for @chatStarterPlanToday.
  ///
  /// In en, this message translates to:
  /// **'Help me plan today with my open tasks'**
  String get chatStarterPlanToday;

  /// No description provided for @chatStarterToday.
  ///
  /// In en, this message translates to:
  /// **'What stands out in what I recorded today?'**
  String get chatStarterToday;

  /// No description provided for @chatStarterWeek.
  ///
  /// In en, this message translates to:
  /// **'What did my records show this week?'**
  String get chatStarterWeek;

  /// No description provided for @technicalDetails.
  ///
  /// In en, this message translates to:
  /// **'Technical details'**
  String get technicalDetails;

  /// No description provided for @chatInputHint.
  ///
  /// In en, this message translates to:
  /// **'Ask or tell me something'**
  String get chatInputHint;

  /// No description provided for @insightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Insights'**
  String get insightsTitle;

  /// No description provided for @insightBasedOn.
  ///
  /// In en, this message translates to:
  /// **'Based on {count, plural, =1{1 record} other{{count} records}}'**
  String insightBasedOn(int count);

  /// No description provided for @insightWhereFrom.
  ///
  /// In en, this message translates to:
  /// **'Where it came from'**
  String get insightWhereFrom;

  /// No description provided for @insightUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get insightUnpin;

  /// No description provided for @insightPin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get insightPin;

  /// No description provided for @insightNotHelpful.
  ///
  /// In en, this message translates to:
  /// **'Not helpful'**
  String get insightNotHelpful;

  /// No description provided for @insightDiscuss.
  ///
  /// In en, this message translates to:
  /// **'Talk about this'**
  String get insightDiscuss;

  /// No description provided for @insightUntitledRecord.
  ///
  /// In en, this message translates to:
  /// **'Untitled record'**
  String get insightUntitledRecord;

  /// No description provided for @horizonteDrawerGroupGoTo.
  ///
  /// In en, this message translates to:
  /// **'Go to'**
  String get horizonteDrawerGroupGoTo;

  /// No description provided for @personasMenu.
  ///
  /// In en, this message translates to:
  /// **'Personas'**
  String get personasMenu;

  /// No description provided for @personaJoinsConversations.
  ///
  /// In en, this message translates to:
  /// **'Joins conversations'**
  String get personaJoinsConversations;

  /// No description provided for @personaEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit persona'**
  String get personaEdit;

  /// No description provided for @personaDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete persona'**
  String get personaDelete;

  /// No description provided for @personaChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a persona'**
  String get personaChoose;

  /// No description provided for @personasEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Personas read your records from different angles and talk with you.'**
  String get personasEmptyBody;

  /// No description provided for @calendarKindRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get calendarKindRecord;

  /// No description provided for @calendarKindTask.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get calendarKindTask;

  /// No description provided for @calendarKindTaskDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get calendarKindTaskDone;

  /// No description provided for @calendarDayRecords.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 record} other{{count} records}}'**
  String calendarDayRecords(int count);

  /// No description provided for @calendarDayOpenTasks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 open task} other{{count} open tasks}}'**
  String calendarDayOpenTasks(int count);

  /// No description provided for @calendarLegend.
  ///
  /// In en, this message translates to:
  /// **'The sun grows with the records of the day; a dot marks an open task.'**
  String get calendarLegend;

  /// No description provided for @calendarNothingOnDate.
  ///
  /// In en, this message translates to:
  /// **'Nothing on {date}'**
  String calendarNothingOnDate(Object date);

  /// No description provided for @calendarTasksLoadError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your tasks.'**
  String get calendarTasksLoadError;

  /// No description provided for @agendaTitle.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get agendaTitle;

  /// No description provided for @settingsGroupModel.
  ///
  /// In en, this message translates to:
  /// **'Artificial intelligence'**
  String get settingsGroupModel;

  /// No description provided for @settingsGroupPersonas.
  ///
  /// In en, this message translates to:
  /// **'Personas and comments'**
  String get settingsGroupPersonas;

  /// No description provided for @settingsGroupJournal.
  ///
  /// In en, this message translates to:
  /// **'Journal'**
  String get settingsGroupJournal;

  /// No description provided for @settingsGroupTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks and assistant'**
  String get settingsGroupTasks;

  /// No description provided for @settingsGroupVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice and transcription'**
  String get settingsGroupVoice;

  /// No description provided for @settingsGroupPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Search, privacy and permissions'**
  String get settingsGroupPrivacy;

  /// No description provided for @settingsGroupData.
  ///
  /// In en, this message translates to:
  /// **'Data and backup'**
  String get settingsGroupData;

  /// No description provided for @settingsGroupLumen.
  ///
  /// In en, this message translates to:
  /// **'Lumen on the computer'**
  String get settingsGroupLumen;

  /// No description provided for @settingsGroupGeneral.
  ///
  /// In en, this message translates to:
  /// **'Language and app'**
  String get settingsGroupGeneral;

  /// No description provided for @settingsGroupAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get settingsGroupAdvanced;

  /// No description provided for @settingsAdvancedSummary.
  ///
  /// In en, this message translates to:
  /// **'Lab, diagnostics and usage'**
  String get settingsAdvancedSummary;

  /// No description provided for @settingsStateNoModel.
  ///
  /// In en, this message translates to:
  /// **'No model configured'**
  String get settingsStateNoModel;

  /// No description provided for @settingsStatePersonas.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No persona joins conversations} =1{1 persona joins conversations} other{{count} personas join conversations}}'**
  String settingsStatePersonas(int count);

  /// No description provided for @settingsStateReminderOn.
  ///
  /// In en, this message translates to:
  /// **'Reminder at {time}'**
  String settingsStateReminderOn(Object time);

  /// No description provided for @settingsStateReminderOff.
  ///
  /// In en, this message translates to:
  /// **'Reminder off'**
  String get settingsStateReminderOff;

  /// No description provided for @settingsStateTranscriptionLocal.
  ///
  /// In en, this message translates to:
  /// **'Transcribes on this device'**
  String get settingsStateTranscriptionLocal;

  /// No description provided for @settingsStateTranscriptionCloud.
  ///
  /// In en, this message translates to:
  /// **'Transcribes with the configured service'**
  String get settingsStateTranscriptionCloud;

  /// No description provided for @settingsStateSearchMeaning.
  ///
  /// In en, this message translates to:
  /// **'Search by meaning on'**
  String get settingsStateSearchMeaning;

  /// No description provided for @settingsStateSearchWords.
  ///
  /// In en, this message translates to:
  /// **'Search by words'**
  String get settingsStateSearchWords;

  /// No description provided for @settingsStatePermissionMissing.
  ///
  /// In en, this message translates to:
  /// **'A permission is missing'**
  String get settingsStatePermissionMissing;

  /// No description provided for @settingsStateBackupLast.
  ///
  /// In en, this message translates to:
  /// **'Last automatic backup on {date}'**
  String settingsStateBackupLast(Object date);

  /// No description provided for @settingsStateBackupPending.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup on, none done yet'**
  String get settingsStateBackupPending;

  /// No description provided for @settingsStateBackupOff.
  ///
  /// In en, this message translates to:
  /// **'Automatic backup off'**
  String get settingsStateBackupOff;

  /// No description provided for @settingsStateLumenPaired.
  ///
  /// In en, this message translates to:
  /// **'Paired'**
  String get settingsStateLumenPaired;

  /// No description provided for @settingsStateLumenNotPaired.
  ///
  /// In en, this message translates to:
  /// **'Not paired'**
  String get settingsStateLumenNotPaired;

  /// No description provided for @settingsChangePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get settingsChangePhoto;

  /// No description provided for @settingsDebugSummary.
  ///
  /// In en, this message translates to:
  /// **'Logs, tasks, agents and model usage'**
  String get settingsDebugSummary;

  /// No description provided for @systemAuthorizationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications, microphone, photos and health'**
  String get systemAuthorizationSubtitle;

  /// No description provided for @memoryRecentSection.
  ///
  /// In en, this message translates to:
  /// **'Learned recently'**
  String get memoryRecentSection;

  /// No description provided for @memoryOriginRecord.
  ///
  /// In en, this message translates to:
  /// **'From the entry of {date}'**
  String memoryOriginRecord(Object date);

  /// No description provided for @memoryOriginRecordNoDate.
  ///
  /// In en, this message translates to:
  /// **'From an entry'**
  String get memoryOriginRecordNoDate;

  /// No description provided for @memoryOriginConversation.
  ///
  /// In en, this message translates to:
  /// **'From a conversation on {date}'**
  String memoryOriginConversation(Object date);

  /// No description provided for @memoryOriginLearned.
  ///
  /// In en, this message translates to:
  /// **'Learned on {date}'**
  String memoryOriginLearned(Object date);

  /// No description provided for @memoryOriginProfile.
  ///
  /// In en, this message translates to:
  /// **'Summary of several entries'**
  String get memoryOriginProfile;

  /// No description provided for @memoryDeclared.
  ///
  /// In en, this message translates to:
  /// **'Corrected by you'**
  String get memoryDeclared;

  /// No description provided for @memorySeeSource.
  ///
  /// In en, this message translates to:
  /// **'See source'**
  String get memorySeeSource;

  /// No description provided for @memoryCorrect.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get memoryCorrect;

  /// No description provided for @memoryForget.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get memoryForget;

  /// No description provided for @memoryForgotten.
  ///
  /// In en, this message translates to:
  /// **'Memory forgotten'**
  String get memoryForgotten;

  /// No description provided for @memoryChangeFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not change the memory. Try again.'**
  String get memoryChangeFailed;

  /// No description provided for @memoryUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'Your profile was rewritten'**
  String get memoryUpdateTitle;

  /// No description provided for @memoryUpdateSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 line changed. See and choose.} other{{count} lines changed. See and choose.}}'**
  String memoryUpdateSummary(int count);

  /// No description provided for @memoryUpdateBefore.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get memoryUpdateBefore;

  /// No description provided for @memoryUpdateAfter.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get memoryUpdateAfter;

  /// No description provided for @memoryUpdateBecause.
  ///
  /// In en, this message translates to:
  /// **'Because you recorded'**
  String get memoryUpdateBecause;

  /// No description provided for @memoryUpdateKeepNew.
  ///
  /// In en, this message translates to:
  /// **'Keep the new one'**
  String get memoryUpdateKeepNew;

  /// No description provided for @memoryUpdateKeepOld.
  ///
  /// In en, this message translates to:
  /// **'Go back to the previous one'**
  String get memoryUpdateKeepOld;

  /// No description provided for @memoryEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Nothing remembered yet. What lasts from your entries will appear here.'**
  String get memoryEmptyBody;

  /// No description provided for @knowledgeChangedOn.
  ///
  /// In en, this message translates to:
  /// **'Changed on {date}'**
  String knowledgeChangedOn(Object date);

  /// No description provided for @knowledgeSeeRecord.
  ///
  /// In en, this message translates to:
  /// **'See the latest entry behind it'**
  String get knowledgeSeeRecord;

  /// No description provided for @knowledgeFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get knowledgeFolders;

  /// No description provided for @todayTasksSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing due today.} =1{1 task left today.} other{{count} tasks left today.}}'**
  String todayTasksSummary(int count);

  /// No description provided for @todayEntriesSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No entry yet.} =1{1 entry kept.} other{{count} entries kept.}}'**
  String todayEntriesSummary(int count);

  /// No description provided for @todayOverdue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 overdue} other{{count} overdue}}'**
  String todayOverdue(int count);

  /// No description provided for @todayAfterTime.
  ///
  /// In en, this message translates to:
  /// **'Next, after {time}'**
  String todayAfterTime(Object time);

  /// No description provided for @todayNothingAfter.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled'**
  String get todayNothingAfter;

  /// No description provided for @todayRestIsYours.
  ///
  /// In en, this message translates to:
  /// **'The rest of the day is yours.'**
  String get todayRestIsYours;

  /// No description provided for @todayBackToNow.
  ///
  /// In en, this message translates to:
  /// **'Back to now'**
  String get todayBackToNow;

  /// No description provided for @todayHappened.
  ///
  /// In en, this message translates to:
  /// **'What happened'**
  String get todayHappened;

  /// No description provided for @todayTalk.
  ///
  /// In en, this message translates to:
  /// **'Talk to Segunda Mente'**
  String get todayTalk;

  /// No description provided for @todayTalkHint.
  ///
  /// In en, this message translates to:
  /// **'Ask about your day or your entries'**
  String get todayTalkHint;

  /// No description provided for @focusStart.
  ///
  /// In en, this message translates to:
  /// **'Focus on this task'**
  String get focusStart;

  /// No description provided for @focusTitle.
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get focusTitle;

  /// No description provided for @focusPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get focusPause;

  /// No description provided for @focusResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get focusResume;

  /// No description provided for @focusExit.
  ///
  /// In en, this message translates to:
  /// **'Leave focus'**
  String get focusExit;

  /// No description provided for @focusDone.
  ///
  /// In en, this message translates to:
  /// **'Complete task'**
  String get focusDone;

  /// No description provided for @focusOver.
  ///
  /// In en, this message translates to:
  /// **'Time is up. Complete it or keep going.'**
  String get focusOver;

  /// No description provided for @focusMore.
  ///
  /// In en, this message translates to:
  /// **'5 more minutes'**
  String get focusMore;

  /// No description provided for @focusRemaining.
  ///
  /// In en, this message translates to:
  /// **'{time} remaining'**
  String focusRemaining(Object time);

  /// No description provided for @focusPresetMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String focusPresetMinutes(int minutes);

  /// No description provided for @focusPresetTooltip.
  ///
  /// In en, this message translates to:
  /// **'Set focus duration to {minutes} minutes'**
  String focusPresetTooltip(int minutes);

  /// No description provided for @focusSubtractFive.
  ///
  /// In en, this message translates to:
  /// **'-5 min'**
  String get focusSubtractFive;

  /// No description provided for @focusAddFive.
  ///
  /// In en, this message translates to:
  /// **'+5 min'**
  String get focusAddFive;

  /// No description provided for @focusSubtractFiveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Subtract 5 minutes'**
  String get focusSubtractFiveTooltip;

  /// No description provided for @focusAddFiveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add 5 minutes'**
  String get focusAddFiveTooltip;

  /// No description provided for @inboxFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get inboxFilterAll;

  /// No description provided for @inboxEmptyAll.
  ///
  /// In en, this message translates to:
  /// **'Nothing waiting for you.'**
  String get inboxEmptyAll;

  /// No description provided for @inboxWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing waiting for you.} =1{1 item waiting for you.} other{{count} items waiting for you.}}'**
  String inboxWaiting(int count);

  /// No description provided for @inboxOriginQuestion.
  ///
  /// In en, this message translates to:
  /// **'A question from the AI'**
  String get inboxOriginQuestion;

  /// No description provided for @inboxOriginProposal.
  ///
  /// In en, this message translates to:
  /// **'The AI suggests, you decide'**
  String get inboxOriginProposal;

  /// No description provided for @inboxOriginComment.
  ///
  /// In en, this message translates to:
  /// **'News in one of your entries'**
  String get inboxOriginComment;

  /// No description provided for @inboxOverdueTask.
  ///
  /// In en, this message translates to:
  /// **'Overdue task · {date}'**
  String inboxOverdueTask(Object date);

  /// No description provided for @inboxPhotoOrAction.
  ///
  /// In en, this message translates to:
  /// **'Sent something new'**
  String get inboxPhotoOrAction;

  /// No description provided for @captureTalk.
  ///
  /// In en, this message translates to:
  /// **'Talk to Segunda Mente'**
  String get captureTalk;

  /// No description provided for @entryEditTime.
  ///
  /// In en, this message translates to:
  /// **'Change date and time'**
  String get entryEditTime;

  /// No description provided for @entryEditPlace.
  ///
  /// In en, this message translates to:
  /// **'Change place'**
  String get entryEditPlace;

  /// No description provided for @entryConversation.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get entryConversation;

  /// No description provided for @entryPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo from the entry'**
  String get entryPhoto;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
