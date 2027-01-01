// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get preparingSelectedPhotos => 'Preparando fotos…';

  @override
  String get selectedPhotosPreparationFailed =>
      'Não foi possível preparar algumas fotos. Tente novamente ou remova as fotos marcadas.';

  @override
  String get timesLabel => 'Vezes';

  @override
  String modelSetAsDefault(Object modelId) {
    return 'Definir $modelId como modelo padrão';
  }

  @override
  String get retry => 'Tentar novamente';

  @override
  String get unknownModel => 'Modelo desconhecido';

  @override
  String get notSet => 'Não definido';

  @override
  String get confirmClear => 'Confirmar limpeza';

  @override
  String get confirmClearTokenMessage =>
      'Limpar o usuário atual? Você precisará inserir o ID de usuário novamente.';

  @override
  String get cancel => 'Cancelar';

  @override
  String get confirm => 'Confirmar';

  @override
  String get tokenCleared => 'Usuário limpo';

  @override
  String get selectDateRangeOptional =>
      'Selecionar intervalo de datas (opcional):';

  @override
  String get startDate => 'Data inicial';

  @override
  String get endDate => 'Data final';

  @override
  String get select => 'Selecionar';

  @override
  String get processLimitOptional => 'Limite de processamento (opcional)';

  @override
  String get leaveEmptyForAll => 'Deixe vazio para processar tudo';

  @override
  String get startProcessing => 'Iniciar processamento';

  @override
  String get userIdNotFound => 'ID de usuário não encontrado';

  @override
  String createTaskFailed(Object error) {
    return 'Falha ao criar tarefa: $error';
  }

  @override
  String get reprocessCards => 'Reprocessar cartões';

  @override
  String get reprocessCardsTaskCreated =>
      'Pedido de reprocessamento enfileirado no Super Agent';

  @override
  String get reprocessCardsDownstreamMode => 'Escopo';

  @override
  String get reprocessCardsCardOnly => 'Somente cartões';

  @override
  String get reprocessCardsCardOnlyDesc =>
      'Peça ao Super Agent para revisar e regenerar os cartões de timeline selecionados.';

  @override
  String get reprocessCardsRerunDownstream =>
      'Cartões e acompanhamentos relacionados';

  @override
  String get reprocessCardsRerunDownstreamDesc =>
      'Peça ao Super Agent para também considerar atualizações relacionadas de PKM e insights quando necessário.';

  @override
  String get reanalyzeMediaAssets => 'Reler anexos de mídia';

  @override
  String get reanalyzeMediaAssetsDesc =>
      'Peça ao Super Agent para inspecionar novamente as mídias anexadas ao regenerar cartões.';

  @override
  String get regenerateComments => 'Regenerar comentários';

  @override
  String get regenerateCommentsTaskCreated =>
      'Tarefa de regeneração de comentários criada, rodando em segundo plano';

  @override
  String get rebuildSearchIndex => 'Reconstruir índice de busca';

  @override
  String get rebuildSearchIndexSuccess =>
      'Índice de busca reconstruído com sucesso';

  @override
  String get rebuildSearchIndexFailed => 'Falha ao reconstruir índice de busca';

  @override
  String get clearData => 'Limpar dados';

  @override
  String get confirmClearDataMessage => 'Limpar dados?';

  @override
  String get confirmClearDataDeletesWorkspaceMessage =>
      'Todos os dados locais do workspace do usuário atual serão excluídos, incluindo cartões, mídia, arquivos de conhecimento, insights, memória, histórico de chat e estado do sistema.\n\nEsta ação não pode ser desfeita!';

  @override
  String get clearFailedAgentContexts =>
      'Limpar contexto de conversa com falha';

  @override
  String get confirmClearFailedAgentContextsMessage =>
      'Limpar o contexto de conversa salvo dos agentes Insight e Schedule? Isso é útil depois de trocar modelos quando mensagens antigas dos agentes deixam de ser compatíveis. Fatos, cartões, conhecimento, memórias e configurações de modelo não serão excluídos.';

  @override
  String failedAgentContextsCleared(Object count) {
    return '$count contexto(s) de conversa salvo(s) foram limpos';
  }

  @override
  String clearFailedAgentContextsFailed(Object error) {
    return 'Falha ao limpar contexto de conversa: $error';
  }

  @override
  String get cloneToTestUser => 'Clonar para usuário de teste';

  @override
  String get confirmCloneToTestUserMessage =>
      'Copiar o workspace atual para um novo usuário local de teste e alternar para ele. O estado de runtime dos agentes não será copiado. Seus dados atuais não serão modificados.';

  @override
  String get testUserIdLabel => 'ID do usuário de teste';

  @override
  String get testUserIdHelper => 'Use letras, números, hífen ou sublinhado.';

  @override
  String get testUserIdInvalid =>
      'Use apenas letras, números, hífen ou sublinhado.';

  @override
  String get overwriteExistingTestUser =>
      'Substituir usuário de teste existente com o mesmo ID';

  @override
  String testUserCloneSuccess(Object userId) {
    return 'Alternado para o usuário de teste $userId';
  }

  @override
  String testUserCloneFailed(Object error) {
    return 'Falha ao clonar usuário de teste: $error';
  }

  @override
  String get dataClearedSuccess => 'Dados limpos com sucesso';

  @override
  String clearDataFailed(Object error) {
    return 'Falha ao limpar dados: $error';
  }

  @override
  String get personalCenter => 'Central pessoal';

  @override
  String get viewLogs => 'Ver logs';

  @override
  String get systemAuthorization => 'Autorização do sistema';

  @override
  String get aiCharacterConfig => 'Configuração de personagem AI';

  @override
  String get modelConfig => 'Configuração de modelo';

  @override
  String get agentConfig => 'Configuração de agente';

  @override
  String get experimentalLab => 'Laboratório';

  @override
  String get experimentalLabDescription =>
      'Recursos experimentais que podem mudar ou ser movidos depois.';

  @override
  String get modelUsageStats => 'Estatísticas de uso de modelo';

  @override
  String get asyncTaskList => 'Lista de tarefas assíncronas';

  @override
  String get clearLocalToken => 'Limpar usuário';

  @override
  String get insightCardTemplates => 'Modelos de cartões de insight';

  @override
  String get timelineCardTemplates => 'Modelos de cartões de timeline';

  @override
  String get logViewer => 'Visualizador de logs';

  @override
  String get autoRefresh => 'Atualização automática';

  @override
  String get lineCount => 'Contagem de linhas: ';

  @override
  String get all => 'Todos';

  @override
  String get schedule => 'Agenda';

  @override
  String loadStatsFailed(Object error) {
    return 'Falha ao carregar estatísticas: $error';
  }

  @override
  String get overview => 'Visão geral';

  @override
  String get daily => 'Diário';

  @override
  String get modelStatsByAgent => 'Por agente';

  @override
  String get detail => 'Detalhe';

  @override
  String get date => 'Data';

  @override
  String get agent => 'Agente';

  @override
  String get noData => 'Sem dados';

  @override
  String get totalCalls => 'Chamadas totais';

  @override
  String get calls => 'Chamadas';

  @override
  String callsCount(Object count) {
    return '$count chamadas';
  }

  @override
  String get selectDateRange => 'Selecionar intervalo de datas';

  @override
  String get totalTokens => 'Total de tokens';

  @override
  String get cacheRate => 'Taxa de cache';

  @override
  String get promptTokens => 'Tokens de prompt';

  @override
  String get completionTokens => 'Tokens de completion';

  @override
  String get cachedTokens => 'Tokens em cache';

  @override
  String get thoughtTokens => 'Tokens de pensamento';

  @override
  String get prompt => 'Prompt';

  @override
  String get completion => 'Completion';

  @override
  String get cached => 'Cached';

  @override
  String get thought => 'Thought';

  @override
  String get model => 'Modelo';

  @override
  String get scene => 'Cena';

  @override
  String get sceneId => 'ID da cena';

  @override
  String get tokenUsage => 'Uso de tokens';

  @override
  String get handler => 'Handler';

  @override
  String get modelBreakdown => 'Distribuição por modelo';

  @override
  String get callDetails => 'Detalhes da chamada';

  @override
  String recordDetailsTitle(Object scene) {
    return 'Detalhes do registro: $scene';
  }

  @override
  String saveLlmConfigFailed(Object error) {
    return 'Falha ao salvar configuração LLM: $error';
  }

  @override
  String get webHtmlPreviewUnavailable =>
      'A prévia HTML não está disponível na web. Veja no celular.';

  @override
  String saveUserInfoFailed(Object error) {
    return 'Falha ao salvar informações do usuário: $error';
  }

  @override
  String get totalEstimatedCost => 'Custo estimado total';

  @override
  String get close => 'Fechar';

  @override
  String get totalTokenConsumption => 'Consumo total de tokens';

  @override
  String get dataLoadFailedRetry =>
      'Falha ao carregar dados, tente novamente mais tarde.';

  @override
  String get timelineLoadFailedRetry =>
      'Falha ao carregar timeline, tente novamente mais tarde.';

  @override
  String get newPerspective => 'Nova perspectiva';

  @override
  String get startPoint => 'Início';

  @override
  String get endPoint => 'Fim';

  @override
  String get originalInput => 'Entrada original';

  @override
  String get referenceContent => 'Conteúdo de referência';

  @override
  String referenceWithTitle(Object title) {
    return 'Referência: $title';
  }

  @override
  String get actionCenterTitle => 'Ações pendentes';

  @override
  String get noPendingActions => 'Nenhuma ação pendente';

  @override
  String get clarificationNeeded => 'Segunda Mente quer confirmar';

  @override
  String get clarificationTextHint => 'Digite uma resposta curta';

  @override
  String get clarificationTextRequired =>
      'Adicione uma resposta curta primeiro';

  @override
  String get clarificationAnswered => 'Respondido';

  @override
  String clarificationAnswerPrefix(Object answer) {
    return 'Resposta: $answer';
  }

  @override
  String get answerSaved => 'Resposta salva';

  @override
  String get clarificationOtherAnswer => 'Entrada manual';

  @override
  String get clarificationNotSure => 'Não tenho certeza / prefiro não dizer';

  @override
  String get yes => 'Sim';

  @override
  String get no => 'Não';

  @override
  String get footprintMap => 'Mapa de pegadas';

  @override
  String get waypointPlaces => 'Locais de passagem';

  @override
  String get unknownPlace => 'Local desconhecido';

  @override
  String get releaseToSend => 'Solte para enviar';

  @override
  String get selectFromAlbum => 'Selecionar do álbum';

  @override
  String get clipboardPreviewTitle => 'Nova área de transferência';

  @override
  String get clipboardPreviewImageTitle => 'Imagem da área de transferência';

  @override
  String get clipboardPreviewImageDescription => 'Imagem pronta para adicionar';

  @override
  String get clipboardPreviewUnprocessed => 'Ainda não colado';

  @override
  String get clipboardPreviewPasteToInput => 'Colar na entrada';

  @override
  String get clipboardPreviewAddImageToInput => 'Adicionar imagem';

  @override
  String get clipboardPreviewImageFailed =>
      'Não foi possível ler a imagem da área de transferência';

  @override
  String get playing => 'Reproduzindo...';

  @override
  String get sendLabel => 'Enviar';

  @override
  String attachedImagesMessage(Object count) {
    return '$count imagem(ns) enviada(s)';
  }

  @override
  String attachedFilesMessage(Object count) {
    return '$count arquivo(s) enviado(s)';
  }

  @override
  String knowledgeItemsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get knowledgeSourceLink => 'fonte';

  @override
  String get noTaskData => 'Sem dados da tarefa';

  @override
  String createdAtDate(Object date) {
    return 'Criado: $date';
  }

  @override
  String updatedAtDate(Object date) {
    return 'Atualizado: $date';
  }

  @override
  String durationLabel(Object duration) {
    return 'Duração: $duration';
  }

  @override
  String retryCount(Object count) {
    return 'Tentativa: $count';
  }

  @override
  String get loadDetailFailedRetry =>
      'Falha ao carregar detalhes, tente novamente mais tarde.';

  @override
  String get loadFailed => 'Falha ao carregar';

  @override
  String loadHistoryFailed(Object error) {
    return 'Falha ao carregar o histórico: $error';
  }

  @override
  String get reload => 'Recarregar';

  @override
  String get aiInsightDetail => 'Detalhe do insight';

  @override
  String relatedRecordsCount(Object count) {
    return 'Registros relacionados ($count)';
  }

  @override
  String get noRelatedRecords => 'Sem registros relacionados';

  @override
  String get useFingerprintToUnlock =>
      'Use a impressão digital para desbloquear';

  @override
  String get locked => 'Bloqueado';

  @override
  String get memexLocked => 'Segunda Mente está bloqueada';

  @override
  String get calendarShortSun => 'Dom';

  @override
  String get calendarShortMon => 'Seg';

  @override
  String get calendarShortTue => 'Ter';

  @override
  String get calendarShortWed => 'Qua';

  @override
  String get calendarShortThu => 'Qui';

  @override
  String get calendarShortFri => 'Sex';

  @override
  String get calendarShortSat => 'Sáb';

  @override
  String get calendarPreviousMonth => 'Mês anterior';

  @override
  String get calendarNextMonth => 'Próximo mês';

  @override
  String get calendarOnThisDay => 'Neste dia';

  @override
  String calendarYearsAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Há $count anos',
      one: 'Há 1 ano',
    );
    return '$_temp0';
  }

  @override
  String noRecordsOnDate(Object date) {
    return 'Sem registros em $date';
  }

  @override
  String get footprintPath => 'Caminho de pegadas';

  @override
  String get lifeCompositionTable => 'Composição da vida';

  @override
  String get emotionReframe => 'Reenquadramento emocional';

  @override
  String get chronicleOfThings => 'Crônica das coisas';

  @override
  String get goalProgress => 'Progresso da meta';

  @override
  String get trendChart => 'Gráfico de tendência';

  @override
  String get comparisonChart => 'Gráfico de comparação';

  @override
  String get todayTimeFlow => 'Fluxo de tempo de hoje';

  @override
  String get aiInputHint => 'Seja memória ou presente, estou aqui...';

  @override
  String get contentNoticeCaption =>
      'Não registre dados de clientes, contas ou documentos do banco.';

  @override
  String get contentNoticeSettingsDesc =>
      'Este app é um diário pessoal. Não digite nem importe conteúdo sensível de trabalho ou do banco.';

  @override
  String get refreshSuperAgentStateTooltip =>
      'Limpar contexto do agente da Segunda Mente';

  @override
  String get refreshSuperAgentStateTitle =>
      'Limpar contexto histórico do agente da Segunda Mente?';

  @override
  String get refreshSuperAgentStateMessage =>
      'O histórico visível do chat permanecerá, mas o contexto histórico de runtime do agente da Segunda Mente será limpo e as respostas futuras começarão com um contexto novo. Memória persistente, arquivos da base de conhecimento, cartões e outros dados salvos não serão afetados. Use isto quando o agente da Segunda Mente continuar se comportando de forma anormal. Continuar?';

  @override
  String get refreshSuperAgentStateActiveRunMessage =>
      'Aguarde a mensagem atual do agente da Segunda Mente terminar antes de limpar o contexto.';

  @override
  String get refreshSuperAgentStateSuccess =>
      'Contexto do agente da Segunda Mente limpo';

  @override
  String refreshSuperAgentStateFailed(Object error) {
    return 'Falha ao limpar contexto do agente da Segunda Mente: $error';
  }

  @override
  String get nothingHere => 'Ainda não há nada aqui';

  @override
  String get nothingHereHint =>
      'Toque no botão abaixo para criar seu primeiro cartão';

  @override
  String get agentProcessing => 'AI está processando...';

  @override
  String get keepAppOpen => 'Não feche o app';

  @override
  String get processingEllipsis => 'Processando...';

  @override
  String get agentBackgroundTitle => 'Agente da Segunda Mente';

  @override
  String get agentBackgroundPausedTitle => 'Agente da Segunda Mente pausado';

  @override
  String get agentBackgroundNeedsAttentionTitle =>
      'Agente da Segunda Mente precisa de atenção';

  @override
  String get agentBackgroundStageIdle => 'Ocioso';

  @override
  String get agentBackgroundStageProcessing => 'Processando';

  @override
  String get agentBackgroundStageQueued => 'Na fila';

  @override
  String get agentBackgroundStageRetrying => 'Aguardando nova tentativa';

  @override
  String get agentBackgroundStagePaused => 'Pausado';

  @override
  String get agentBackgroundStageCompleted => 'Concluído';

  @override
  String get agentBackgroundStageNeedsAttention => 'Precisa de atenção';

  @override
  String get agentBackgroundStageAnalyzingMedia => 'Analisando mídia';

  @override
  String get agentBackgroundStageGeneratingCard => 'Gerando cartão';

  @override
  String get agentBackgroundStageUpdatingKnowledge =>
      'Atualizando conhecimento';

  @override
  String get agentBackgroundStagePreparingComment => 'Preparando comentário';

  @override
  String get agentBackgroundStageRoutingFollowUps => 'Roteando acompanhamentos';

  @override
  String agentBackgroundTaskSummary(
      Object running, Object pending, Object retrying) {
    return 'Executando $running, pendentes $pending, nova tentativa $retrying';
  }

  @override
  String agentBackgroundTaskDetail(Object count) {
    return 'Processando $count tarefa(s) na fila.';
  }

  @override
  String get agentBackgroundNoTasks => 'Nenhuma tarefa em segundo plano.';

  @override
  String get agentBackgroundStarting => 'O processamento está começando.';

  @override
  String get agentBackgroundCompletedDetail =>
      'Todas as tarefas em segundo plano terminaram.';

  @override
  String get agentBackgroundFailedDetail => 'O processamento parou com erro.';

  @override
  String get agentBackgroundPausedDetail =>
      'O processamento está pausado e continuará depois.';

  @override
  String get agentBackgroundQueuedDetail =>
      'Aguardando a próxima etapa de processamento.';

  @override
  String get agentBackgroundRetryingDetail =>
      'A etapa atual será tentada novamente automaticamente.';

  @override
  String get agentBackgroundAnalyzeMediaDetail =>
      'Lendo anexos e contexto local.';

  @override
  String get agentBackgroundGeneratingCardDetail =>
      'Transformando o registro em um cartão de timeline.';

  @override
  String get agentBackgroundUpdatingKnowledgeDetail =>
      'Atualizando conhecimento e memória locais.';

  @override
  String get agentBackgroundPreparingCommentDetail =>
      'Preparando um acompanhamento do assistente.';

  @override
  String get agentBackgroundRoutingFollowUpsDetail =>
      'Verificando ações de acompanhamento para este cartão.';

  @override
  String agentBackgroundPausedStatus(Object summary) {
    return 'Pausado - $summary';
  }

  @override
  String agentBackgroundNeedsAttentionStatus(Object summary) {
    return 'Precisa de atenção - $summary';
  }

  @override
  String get settings => 'Configurações';

  @override
  String get languageSettings => 'Idioma';

  @override
  String get languageSettingsDesc => 'Alterar o idioma de exibição do app';

  @override
  String get knowledgeNewDiscovery => 'Nova descoberta de conhecimento';

  @override
  String discoveredNewInsightsCount(Object count) {
    return '$count novo(s) insight(s) descoberto(s)';
  }

  @override
  String updatedExistingInsightsCount(Object count) {
    return '$count insight(s) existente(s) atualizado(s)';
  }

  @override
  String get sectionNewInsights => 'Novos insights';

  @override
  String get sectionUpdatedInsights => 'Insights atualizados';

  @override
  String get unnamedInsight => 'Insight sem nome';

  @override
  String get copiedToClipboard => 'Copiado para a área de transferência';

  @override
  String get copy => 'Copiar';

  @override
  String get selectedLocation => 'Local selecionado';

  @override
  String get confirmLocationName => 'Confirmar nome do local';

  @override
  String get confirmLocationNameHint =>
      'Você pode editar o nome (as coordenadas ficam iguais)';

  @override
  String get nameLabel => 'Nome';

  @override
  String get inputPlaceNameHint => 'Digite o nome do local...';

  @override
  String currentCoordinates(Object lat, Object lng) {
    return 'Coordenadas: $lat, $lng';
  }

  @override
  String get confirmLocation => 'Confirmar local';

  @override
  String get welcomeToMemex => 'Boas-vindas à Segunda Mente';

  @override
  String get createUserIdToStart => 'Crie seu perfil';

  @override
  String get userIdLabel => 'Seu nome / apelido';

  @override
  String get userIdHint => 'Digite seu nome ou apelido';

  @override
  String get pleaseEnterUserId => 'Digite seu nome';

  @override
  String get userIdMaxLength => 'O nome não deve exceder 50 caracteres';

  @override
  String get startUsing => 'Continuar';

  @override
  String get userIdTip => 'Isso será usado para personalizar sua experiência.';

  @override
  String get setupModelConfigComplete => 'Concluir e seguir';

  @override
  String get aiService => 'Serviço de modelos Segunda Mente';

  @override
  String get aiModelHubTitle => 'Modelos e serviços AI';

  @override
  String get aiModelHubSubtitle =>
      'Conecte seu próprio provedor, como o ChatGPT por login ou uma chave de API. O roteamento avançado de modelos fica disponível quando você precisar.';

  @override
  String get aiSetupCurrentStatusTitle => 'Configuração atual';

  @override
  String get dataRouteTitle => 'Para onde vão seus dados';

  @override
  String get dataRouteTranscription => 'Transcrição de áudio';

  @override
  String get dataRouteChat => 'Resumo e conversa';

  @override
  String dataRouteAudioSentTo(String host) {
    return 'O áudio é enviado para $host.';
  }

  @override
  String dataRouteTextSentTo(String host) {
    return 'O texto é enviado para $host.';
  }

  @override
  String dataRouteModel(String provider, String model) {
    return '$provider · $model';
  }

  @override
  String get dataRouteNone =>
      'Nenhum modelo configurado, então nada é enviado.';

  @override
  String get aiSetupStatusNotConfiguredTitle => 'Serviço AI não configurado';

  @override
  String get aiSetupStatusNotConfiguredDescription =>
      'Escolha um método de conexão para ativar a organização AI de registros, mídia e insights.';

  @override
  String get aiSetupStatusMemexTitle =>
      'Usando o serviço oficial Segunda Mente';

  @override
  String get aiSetupStatusMemexDescription =>
      'Segunda Mente usará a conexão oficial e credenciais de API gerenciadas pela sua conta Segunda Mente.';

  @override
  String get aiSetupStatusCustomTitle =>
      'Usando configurações de provedor personalizado';

  @override
  String get aiSetupStatusCustomDescription =>
      'Segunda Mente usará suas credenciais de provedor configuradas e seleções de papéis de modelo.';

  @override
  String get aiSetupChooseConnectionTitle => 'Escolha um método de conexão';

  @override
  String get aiSetupChooseConnectionDescription =>
      'Comece pelo caminho que combina com a forma como você quer que Segunda Mente acesse modelos AI.';

  @override
  String get aiSetupOfficialRouteDescription =>
      'Entre no Segunda Mente para usar o serviço oficial de IA.';

  @override
  String get aiSetupCustomRouteDescription =>
      'Adicione seu próprio provedor e sua chave de API.';

  @override
  String get modelRolesTitle => 'Escolha o modelo principal';

  @override
  String get textModelRoleTitle => 'Modelo principal';

  @override
  String get aiSetupAdvancedCustomizationDescription =>
      'Para usuários avançados que querem que agentes individuais usem provedores ou configurações de modelo diferentes.';

  @override
  String get locationProviderSettings => 'Provedor de localização';

  @override
  String get speechProviderSettings => 'Transcrição de fala';

  @override
  String get advancedAgentModelAssignments =>
      'Atribuições de modelo por agente';

  @override
  String get openAdvancedAgentModelAssignments =>
      'Substituir agentes individuais';

  @override
  String get aiServiceMemexRouteTitle => 'Conectar pelo Segunda Mente';

  @override
  String get aiServiceCustomApiRouteTitle => 'Tenho uma chave API';

  @override
  String get enableAiService => 'Conectar com Segunda Mente';

  @override
  String get aiServiceReadyToast => 'Organização AI ativada';

  @override
  String get aiServiceSettingsDescription =>
      'Se você não tem uma chave API, use uma conta Segunda Mente para conectar a serviços de modelos populares.';

  @override
  String get skipForNow => 'Pular por enquanto';

  @override
  String get clearAuth => 'Limpar autorização';

  @override
  String get authorizing => 'Autorizando...';

  @override
  String authFailed(Object error) {
    return 'Falha na autorização: $error';
  }

  @override
  String get authorized => 'Autorizado';

  @override
  String authorizedAs(Object email) {
    return 'Autorizado como $email';
  }

  @override
  String get authorizedSuccessfully => 'Autorizado com sucesso';

  @override
  String get reAuthorize => 'Reautorizar';

  @override
  String get authorizeWithOpenAi => 'Autorizar com OpenAI';

  @override
  String get authorizeWithGoogle => 'Autorizar com Google';

  @override
  String get config => 'Configuração';

  @override
  String get calendar => 'Calendário';

  @override
  String get reminders => 'Lembretes';

  @override
  String get writeToSystemFailed => 'Falha ao escrever no sistema';

  @override
  String permissionRequired(Object name) {
    return 'Permissão de $name necessária';
  }

  @override
  String permissionRationale(Object name) {
    return 'Permita que o app acesse $name em Configurações para que possamos criar isso para você.';
  }

  @override
  String get goToSettings => 'Ir para Configurações';

  @override
  String get unknownAction => 'Ação desconhecida';

  @override
  String get discoveredCalendarEvent => 'Evento de calendário encontrado';

  @override
  String get discoveredReminder => 'Lembrete encontrado';

  @override
  String get addToCalendar => 'Adicionar à agenda';

  @override
  String get addToReminders => 'Adicionar aos lembretes';

  @override
  String get systemActionPendingExplanation =>
      'Ainda não foi adicionado. Toque abaixo para solicitar permissão e adicioná-lo ao dispositivo.';

  @override
  String addedToSuccess(Object target) {
    return 'Adicionado a $target com sucesso';
  }

  @override
  String get ignore => 'Ignorar';

  @override
  String get confirmDelete => 'Confirmar exclusão';

  @override
  String get confirmDeleteSessionMessage =>
      'Excluir esta conversa? Isso não pode ser desfeito.';

  @override
  String get delete => 'Excluir';

  @override
  String get deleteSuccess => 'Excluído com sucesso';

  @override
  String deleteFailed(Object error) {
    return 'Falha ao excluir: $error';
  }

  @override
  String daysAgo(Object count) {
    return '$count dias atrás';
  }

  @override
  String get chatHistory => 'Histórico de chat';

  @override
  String get enterFullScreenTooltip => 'Entrar em tela cheia';

  @override
  String get exitFullScreenTooltip => 'Sair da tela cheia';

  @override
  String get noConversations => 'Sem conversas';

  @override
  String loadSessionListFailed(Object error) {
    return 'Falha ao carregar lista de sessões: $error';
  }

  @override
  String yesterdayAt(Object time) {
    return 'Ontem $time';
  }

  @override
  String get newChat => 'Novo chat';

  @override
  String messageCount(Object count) {
    return '$count mensagens';
  }

  @override
  String get organize => 'Organizar';

  @override
  String get pkmCategoryProject => 'Projetos';

  @override
  String get pkmCategoryProjectSubtitle => 'O que tem meta e data para acabar.';

  @override
  String get pkmCategoryArea => 'Áreas';

  @override
  String get pkmCategoryAreaSubtitle => 'O que você cuida o tempo todo.';

  @override
  String get pkmCategoryResource => 'Recursos';

  @override
  String get pkmCategoryResourceSubtitle =>
      'Assuntos de que você gosta ou pode usar depois.';

  @override
  String get pkmCategoryArchive => 'Arquivo';

  @override
  String get pkmCategoryArchiveSubtitle => 'O que terminou ou está parado.';

  @override
  String get recentChanges => 'Mudanças recentes';

  @override
  String get noRecentChangesInThreeDays => 'Nada guardado aqui ainda';

  @override
  String get unpinned => 'Desafixado';

  @override
  String get pinnedStyle => 'Estilo fixado';

  @override
  String get pinnedDocuments => 'Fixados';

  @override
  String get pinDocument => 'Fixar documento';

  @override
  String get unpinDocument => 'Desafixar documento';

  @override
  String operationFailed(Object error) {
    return 'Operação falhou: $error';
  }

  @override
  String get sortUpdated => 'Ordem de classificação atualizada';

  @override
  String sortSaveFailed(Object error) {
    return 'Falha ao salvar classificação: $error';
  }

  @override
  String get insightCardDeleted => 'Cartão de insight excluído';

  @override
  String deleteFailedShort(Object error) {
    return 'Falha ao excluir: $error';
  }

  @override
  String get knowledgeInsight => 'Insight de conhecimento';

  @override
  String get completeSort => 'Concluir classificação';

  @override
  String get insightUnavailableMessage =>
      'Este insight ainda está sendo gerado ou foi atualizado. Atualize os insights e tente novamente depois.';

  @override
  String get artifactOpen => 'Abrir';

  @override
  String get updating => 'Atualizando...';

  @override
  String get update => 'Atualizar';

  @override
  String get enabled => 'Ativado';

  @override
  String get disabled => 'Desativado';

  @override
  String confirmDeleteCharacter(Object name) {
    return 'Excluir personagem \"$name\"? Isso não pode ser desfeito.';
  }

  @override
  String get configureAiCharacter => 'Configurar personagem AI';

  @override
  String get addCharacter => 'Adicionar personagem';

  @override
  String get addCharacterSubtitle =>
      'Escolha personagens AI para entrar no seu time de insights. Eles analisarão seus dados de vida por diferentes ângulos.';

  @override
  String get noCharacters => 'Sem personagens';

  @override
  String loadCharacterFailed(Object error) {
    return 'Falha ao carregar personagens: $error';
  }

  @override
  String get noTags => 'Sem tags';

  @override
  String get createSuccess => 'Criado com sucesso';

  @override
  String get updateSuccess => 'Atualizado com sucesso';

  @override
  String saveFailed(Object error) {
    return 'Falha ao salvar: $error';
  }

  @override
  String get newCharacter => 'Novo personagem';

  @override
  String get editCharacter => 'Editar personagem';

  @override
  String get save => 'Salvar';

  @override
  String get characterName => 'Nome do personagem';

  @override
  String get characterNameHint => 'Dê um nome ao seu personagem';

  @override
  String get pleaseEnterCharacterName => 'Insira o nome do personagem';

  @override
  String get tagsLabel => 'Tags / etiquetas';

  @override
  String get tagsHint =>
      'ex.: wisdom, recognition, macro\nSepare várias tags com vírgulas';

  @override
  String get characterPersonaLabel => 'Persona do personagem';

  @override
  String get characterPersonaHint =>
      'Inclua persona, guia de estilo, diálogo exemplo, filtros de conhecimento etc.\nUse ## para títulos de seção.';

  @override
  String get characterInterestFilterLabel =>
      'Interesses para seleção automática';

  @override
  String get characterInterestFilterHint =>
      'Temas que ajudam o app a escolher esta persona para comentar em um registro. Separe por vírgula.';

  @override
  String get pleaseEnterCharacterPersona => 'Insira a persona do personagem';

  @override
  String permissionRequestError(Object error) {
    return 'Erro ao solicitar permissão: $error';
  }

  @override
  String get permissionRequiredTitle => 'Permissão necessária';

  @override
  String get permissionPermanentlyDeniedMessage =>
      'Você negou esta permissão permanentemente ou o sistema a exige. Ative-a nas configurações do sistema.';

  @override
  String get getting => 'Obtendo...';

  @override
  String get unauthorized => 'Não autorizado';

  @override
  String get authorizedGoToSettings =>
      'Autorizado. Vá às configurações do sistema para alterar.';

  @override
  String get location => 'Localização';

  @override
  String get locationPermissionReason =>
      'Para registrar lugares e recursos relacionados à localização';

  @override
  String get photos => 'Fotos';

  @override
  String get photosPermissionReason =>
      'Para selecionar fotos, salvar imagens geradas etc.';

  @override
  String get camera => 'Câmera';

  @override
  String get cameraPermissionReason => 'Para tirar fotos e vídeos';

  @override
  String get microphone => 'Microfone';

  @override
  String get microphonePermissionReason =>
      'Para reconhecimento de voz, gravação etc.';

  @override
  String get calendarPermissionReason =>
      'Para registrar agenda e ler eventos do calendário';

  @override
  String get remindersPermissionReason => 'Para registrar e ler seus lembretes';

  @override
  String get fitnessAndMotion => 'Fitness e movimento';

  @override
  String get fitnessPermissionReason =>
      'Para registrar dados de saúde e movimento';

  @override
  String get notification => 'Notificação';

  @override
  String get notificationPermissionReason =>
      'Para enviar agenda e lembretes importantes';

  @override
  String get memexAgentNotificationPermissionTitle =>
      'Manter o agente da Segunda Mente em segundo plano';

  @override
  String get memexAgentNotificationPermissionMessage =>
      'O agente da Segunda Mente roda localmente no seu dispositivo. Com notificações, a Segunda Mente pode mostrar o progresso e continuar processando depois que você sai do app ou desliga a tela. Se as notificações estiverem desativadas, mantenha a Segunda Mente aberto em primeiro plano até a tarefa terminar.';

  @override
  String get loadDetailFailedRetryShort =>
      'Falha ao carregar detalhes, tente novamente mais tarde.';

  @override
  String get total => 'Total geral';

  @override
  String get estimatedCost => 'Custo estimado';

  @override
  String get byAgent => 'Por agente';

  @override
  String get timeUpdated => 'Hora atualizada';

  @override
  String updateFailed(Object error) {
    return 'Falha ao atualizar: $error';
  }

  @override
  String get locationUpdated => 'Localização atualizada';

  @override
  String get confirmDeleteCardMessage =>
      'Excluir este cartão? Isso não pode ser desfeito.';

  @override
  String get cardDetailNotFound => 'Detalhe do cartão não encontrado';

  @override
  String get saySomething => 'Diga algo...';

  @override
  String get relatedMemories => 'Memórias relacionadas';

  @override
  String get viewMore => 'Ver mais';

  @override
  String get relatedRecords => 'Registros relacionados';

  @override
  String get reply => 'Responder';

  @override
  String commentReplyingTo(String name) {
    return 'Respondendo a $name';
  }

  @override
  String get commentCancelReply => 'Cancelar resposta';

  @override
  String get replySent => 'Resposta enviada';

  @override
  String get insightTemplateGalleryTitle => 'Modelos de cartões de insight';

  @override
  String get timelineTemplateGalleryTitle => 'Modelos de cartões de timeline';

  @override
  String get timelineFilterAll => 'TODOS';

  @override
  String get timelineFilterFavorites => 'Favoritos';

  @override
  String get addToFavorites => 'Adicionar aos favoritos';

  @override
  String get removeFromFavorites => 'Remover dos favoritos';

  @override
  String get favoriteEntry => 'Favorito';

  @override
  String get favoritesEmptyTitle => 'Nenhum registro favorito ainda';

  @override
  String get favoritesEmptyHint =>
      'Marque registros como favoritos na tela de detalhes para encontrá-los aqui.';

  @override
  String get insights => 'Insights gerados';

  @override
  String get memoryTitle => 'Memória';

  @override
  String get longTermProfile => 'Perfil de longo prazo';

  @override
  String get recentBuffer => 'Buffer recente';

  @override
  String get agentConfiguration => 'Configuração de agente';

  @override
  String get resetToDefaults => 'Restaurar padrões';

  @override
  String get resetAllAgentConfigurationsTitle =>
      'Restaurar todas as configurações de agentes';

  @override
  String get resetAllAgentConfigurationsMessage =>
      'Tem certeza de que deseja restaurar todas as configurações de agentes para os valores padrão? Esta ação não pode ser desfeita.';

  @override
  String get resetButton => 'Restaurar';

  @override
  String loadDataFailed(Object error) {
    return 'Falha ao carregar dados: $error';
  }

  @override
  String saveConfigFailed(Object error) {
    return 'Falha ao salvar configuração: $error';
  }

  @override
  String get selectLlmClient => 'Selecione o LLM Client:';

  @override
  String get agentConfigurationsReset => 'Configurações de agentes restauradas';

  @override
  String resetFailed(Object error) {
    return 'Falha ao restaurar: $error';
  }

  @override
  String get modelConfiguration => 'Configuração de modelo';

  @override
  String get resetAllConfigurationsTitle => 'Restaurar todas as configurações';

  @override
  String get resetAllModelConfigurationsMessage =>
      'Tem certeza de que deseja restaurar todas as configurações de modelo para os valores padrão? Esta ação não pode ser desfeita.';

  @override
  String get modelConfigurationsReset => 'Configurações de modelo restauradas';

  @override
  String get cannotDeleteDefaultConfiguration =>
      'Não é possível excluir a configuração padrão';

  @override
  String get cannotDeleteConfigurationTitle =>
      'Não é possível excluir configuração';

  @override
  String configUsedByAgentsMessage(Object agentList) {
    return 'Esta configuração está sendo usada pelos seguintes agentes:\n\n$agentList\n\nReatribua esses agentes antes de excluir.';
  }

  @override
  String get ok => 'OK';

  @override
  String get deleteConfigurationTitle => 'Excluir configuração';

  @override
  String confirmDeleteConfigMessage(Object key) {
    return 'Tem certeza de que deseja excluir \"$key\"?';
  }

  @override
  String get defaultLabel => 'Padrão';

  @override
  String get setAsDefault => 'Definir como padrão';

  @override
  String get invalidJsonInExtraField => 'JSON inválido no campo Extra';

  @override
  String get keyAlreadyExists => 'A chave já existe';

  @override
  String get resetConfigurationTitle => 'Restaurar configuração';

  @override
  String get resetConfigurationMessage =>
      'Restaurar esta configuração para os valores padrão iniciais? As mudanças atuais serão perdidas.';

  @override
  String get configurationResetPressSave =>
      'Configuração restaurada. Pressione Salvar para aplicar.';

  @override
  String get addConfiguration => 'Adicionar configuração';

  @override
  String get editConfiguration => 'Editar configuração';

  @override
  String get duplicateConfiguration => 'Duplicar configuração';

  @override
  String get duplicate => 'Duplicar';

  @override
  String get keyIdLabel => 'ID da configuração';

  @override
  String get keyIdHelper =>
      'Nomeie esta configuração, como gemini ou work-gpt.';

  @override
  String get required => 'Obrigatório';

  @override
  String get clientLabel => 'Provedor de modelo';

  @override
  String get providerGroupOpenAi => 'OpenAI';

  @override
  String get providerGroupAnthropic => 'Anthropic';

  @override
  String get providerGroupGoogle => 'Google';

  @override
  String get providerGroupOthers => 'Populares';

  @override
  String get providerOpenAiApiKey => 'API Key';

  @override
  String get providerOpenAiResponses => 'API Key (modo Responses)';

  @override
  String get providerChatGptOauth => 'Conta ChatGPT Pro/Plus';

  @override
  String get providerClaudeApiKey => 'API Key';

  @override
  String get providerBedrockSecret => 'Bedrock Secret key';

  @override
  String get providerGemini => 'Gemini';

  @override
  String get providerGeminiOauth => 'Gemini via Google OAuth';

  @override
  String get providerOpenRouter => 'OpenRouter';

  @override
  String get providerOllama => 'Ollama local';

  @override
  String get providerMemex => 'Serviço proxy Segunda Mente';

  @override
  String get memexSignIn => 'Entrar';

  @override
  String get memexCreateAccount => 'Criar conta';

  @override
  String get memexUsername => 'Nome de usuário';

  @override
  String get memexPassword => 'Senha';

  @override
  String get memexCreateAccountLink => 'Criar conta';

  @override
  String get memexSignInLink => 'Entrar em vez disso';

  @override
  String get memexTopUp =>
      'Adicione créditos para começar a usar Segunda Mente';

  @override
  String get memexTopUpSuccess => 'Crédito adicionado com sucesso!';

  @override
  String get memexFillAllFields => 'Preencha todos os campos';

  @override
  String get memexUsernameTooShort =>
      'O nome de usuário deve ter pelo menos 6 caracteres';

  @override
  String get memexAuthFailed => 'Falha de autenticação';

  @override
  String get memexPaymentFailed => 'Falha ao criar pagamento';

  @override
  String get memexLogout => 'Sair';

  @override
  String get memexTopUpButton => 'Adicionar créditos';

  @override
  String get memexTopUpChooseAmount => 'Escolha um valor';

  @override
  String memexTopUpEstimatedRecords(Object range) {
    return 'Cerca de $range registros';
  }

  @override
  String get memexTopUpPlanStarter => 'Plano Starter';

  @override
  String get memexTopUpPlanEveryday => 'Plano Everyday';

  @override
  String get memexTopUpPlanHighVolume => 'Plano High volume';

  @override
  String get memexTopUpPlanCustom => 'Créditos personalizados';

  @override
  String get memexTopUpPlanStarterSubtitle => 'Bom para testar Segunda Mente';

  @override
  String get memexTopUpPlanEverydaySubtitle => 'Bom para organização regular';

  @override
  String get memexTopUpPlanHighVolumeSubtitle => 'Bom para lotes maiores';

  @override
  String get memexTopUpPlanCustomSubtitle => 'Digite USD 1-10.000';

  @override
  String get memexTopUpCustomEstimate => 'Estimativa baseada no valor inserido';

  @override
  String get memexCustomAmount => 'Valor personalizado';

  @override
  String get memexViewHistory => 'Ver histórico de uso';

  @override
  String memexBalanceLabel(Object amount) {
    return 'Saldo: $amount';
  }

  @override
  String get memexConfirmPassword => 'Confirmar senha';

  @override
  String get memexPasswordMismatch => 'As senhas não coincidem';

  @override
  String memexPayAmount(Object amount) {
    return 'Adicionar $amount';
  }

  @override
  String get modelIdLabel => 'Modelo';

  @override
  String get modelIdHelper => 'ex.: gemini-3.1-pro-preview, gpt-4o';

  @override
  String get fetchingModels => 'Buscando modelos...';

  @override
  String get fetchModelsButton => 'Buscar modelos';

  @override
  String get enterApiKeyFirst =>
      'Digite a API Key primeiro para buscar modelos';

  @override
  String get apiKeyLabel => 'API Key';

  @override
  String get baseUrlLabel => 'Endpoint API';

  @override
  String get advancedSettings => 'Configurações avançadas';

  @override
  String get testConnectionSuccess => 'Conexão bem-sucedida';

  @override
  String get testConnectionFailed => 'Conexão falhou';

  @override
  String get testTypeText => 'Texto';

  @override
  String get testTypeStreaming => 'Stream';

  @override
  String get testTypeJson => 'JSON';

  @override
  String get testTypeVision => 'Visão';

  @override
  String get testTypeAudio => 'Áudio';

  @override
  String get catalogStatusSupported => 'Suportado';

  @override
  String get catalogStatusAccessible => 'Nesta conta';

  @override
  String get catalogStatusUntested => 'Não testado';

  @override
  String get capabilityYes => 'Sim';

  @override
  String get capabilityNo => 'Não';

  @override
  String get capabilityNotTested => 'Não testado';

  @override
  String capabilityMissingWarning(String capabilities) {
    return 'Capacidade ausente: $capabilities';
  }

  @override
  String get testButton => 'Testar';

  @override
  String get testing => 'Testando...';

  @override
  String get proxyUrlOptional => 'Proxy URL (opcional)';

  @override
  String get proxyUrlHelper => 'ex.: http://127.0.0.1:7890';

  @override
  String get temperatureLabel => 'Valor de Temperature';

  @override
  String get topPLabel => 'Valor de Top P';

  @override
  String get maxTokensLabel => 'Máx. tokens';

  @override
  String get extraParamsJson => 'Parâmetros extras (JSON)';

  @override
  String get invalidJson => 'JSON inválido';

  @override
  String get warning => 'Configuração incompleta';

  @override
  String get invalidConfigurationWarning =>
      'A configuração ainda não está completa (por exemplo, falta API Key ou Model ID). Você ainda pode salvar e configurar depois. Continuar?';

  @override
  String invalidModelConfigDetailed(Object agentId, Object configKey) {
    return 'Configure um modelo de IA nas Configurações para usar $agentId ($configKey).';
  }

  @override
  String get discardChangesTitle => 'Sair desta página?';

  @override
  String get discardChangesMessage =>
      'Se você fez alterações, salve antes de sair.';

  @override
  String get discardButton => 'Descartar';

  @override
  String get chooseLanguage => 'Escolher idioma';

  @override
  String get chooseAvatar => 'Escolher avatar';

  @override
  String get configureNow => 'Configurar agora';

  @override
  String get modelNotConfiguredBanner =>
      'Modelo AI ainda não configurado. Configure para liberar todos os recursos.';

  @override
  String get processingStatus => 'Processando';

  @override
  String get waitingForConnectionStatus => 'Aguardando conexão';

  @override
  String get failedStatus => 'Falhou';

  @override
  String get failureReason => 'Motivo da falha';

  @override
  String get unknownError => 'Ocorreu um erro desconhecido';

  @override
  String get enableFitness => 'Ativar Fitness';

  @override
  String get fitnessBannerMessage =>
      'Permita acesso ao fitness para acompanhar dados de saúde e atividade.';

  @override
  String get fitnessDismissTitle => 'Pular acesso ao Fitness?';

  @override
  String get fitnessDismissMessage =>
      'Sem permissão de fitness, o app não poderá coletar automaticamente seus dados de saúde para insights e auto-registro.';

  @override
  String get skipAnyway => 'Pular mesmo assim';

  @override
  String get proModelHint =>
      'Este modelo exige uma assinatura ChatGPT Pro/Plus.';

  @override
  String get searchKnowledgeBase => 'Buscar na base de conhecimento...';

  @override
  String get searchKnowledgeHint =>
      'Digite uma palavra-chave para buscar nomes de arquivos ou conteúdo';

  @override
  String noSearchResults(Object query) {
    return 'Nenhum resultado encontrado para \"$query\"';
  }

  @override
  String get onlyMarkdownPreview => 'Somente prévia Markdown é suportada';

  @override
  String get backupAndRestore => 'Backup e restauração';

  @override
  String get manualBackupAndRestore => 'Backup e restauração manuais';

  @override
  String get backupOperationInProgressNotice =>
      'Aguarde a conclusão da operação de backup ou restauração em andamento.';

  @override
  String get createBackup => 'Criar backup';

  @override
  String get restoreBackup => 'Restaurar backup';

  @override
  String get backupDescription =>
      'Empacote todos os seus dados (cartões, base de conhecimento, insights, configurações) em um arquivo .memex. Salve no iCloud Drive, Google Drive ou qualquer local pelo share sheet.';

  @override
  String get selectBackupFile => 'Selecionar arquivo de backup';

  @override
  String get estimatedSize => 'Tamanho estimado';

  @override
  String get backupComplete => 'Backup criado';

  @override
  String backupFailed(Object error) {
    return 'Backup falhou: $error';
  }

  @override
  String get confirmRestore => 'Confirmar restauração';

  @override
  String get confirmRestoreMessage =>
      'A restauração substituirá todos os dados atuais, incluindo cartões, base de conhecimento, insights e configurações. Isso não pode ser desfeito. Continuar?';

  @override
  String get confirmRestoreFreshInstallMessage =>
      'Isso restaurará seu diário, configurações e histórico a partir deste backup e concluirá a configuração inicial.';

  @override
  String get orDivider => 'ou';

  @override
  String get restoreBackupOnboardingHint =>
      'Recupere seu diário a partir de um arquivo .memex';

  @override
  String get restoreComplete => 'Restauração concluída';

  @override
  String get restoreRestartHint =>
      'Os dados foram restaurados. O app será recarregado para aplicar todas as mudanças.';

  @override
  String restoreFailed(Object error) {
    return 'Restauração falhou: $error';
  }

  @override
  String get invalidBackupFile =>
      'Arquivo de backup inválido. Selecione um arquivo .memex.';

  @override
  String get automaticBackup => 'Backup automático';

  @override
  String get backupLocation => 'Local';

  @override
  String get backupLocationDetails => 'Detalhes do local';

  @override
  String get backupLocationSummary => 'Mostrado no app';

  @override
  String get backupLocationFullPath => 'Caminho completo';

  @override
  String get backupLocationUri => 'URI de acesso à pasta';

  @override
  String get copyBackupLocationPath => 'Copiar caminho';

  @override
  String get backupLocationCopied => 'Local do backup copiado';

  @override
  String androidBackupLocationSelected(Object folderName) {
    return 'Pasta selecionada: $folderName';
  }

  @override
  String get iosICloudBackupLocation => 'iCloud Drive > Memex > Backups';

  @override
  String get iosAppDocumentsBackupLocation =>
      'Files > On My iPhone > Memex > Backups folder';

  @override
  String get autoBackupStatus => 'Status do backup';

  @override
  String get noAutoBackupYet => 'Ainda não há backup automático';

  @override
  String lastBackupAt(Object time) {
    return 'Último backup: $time';
  }

  @override
  String get autoBackupRetention => 'Retenção';

  @override
  String autoBackupRetentionDays(Object days) {
    return '$days dias';
  }

  @override
  String get autoBackupRetentionForever => 'Manter para sempre';

  @override
  String get autoBackupMaxSize => 'Limite de armazenamento';

  @override
  String get createSnapshotNow => 'Fazer backup agora';

  @override
  String get backupLocationMenu => 'Alterar local';

  @override
  String get defaultBackupLocation => 'Pasta padrão de backup';

  @override
  String get defaultBackupLocationAndroidDesc =>
      'Use a pasta de arquivos externos específica da Segunda Mente. Não é necessária permissão de armazenamento.';

  @override
  String get chooseBackupLocation => 'Escolher pasta de backup';

  @override
  String get chooseBackupLocationAndroidDesc =>
      'Escolha uma pasta pelo seletor do Android e conceda acesso persistente à Segunda Mente.';

  @override
  String get storedBackups => 'Backups armazenados';

  @override
  String get noStoredBackups =>
      'Backups automáticos aparecerão aqui depois do primeiro snapshot.';

  @override
  String get backupTypeAutoSnapshot => 'Snapshot automático';

  @override
  String get backupTypeSafetySnapshot => 'Snapshot de segurança';

  @override
  String get backupTypeManualBackup => 'Backup manual';

  @override
  String get refresh => 'Atualizar';

  @override
  String get restoreThisBackup => 'Restaurar este backup';

  @override
  String get deleteThisBackup => 'Excluir este backup';

  @override
  String get confirmDeleteBackup => 'Excluir backup?';

  @override
  String confirmDeleteBackupMessage(Object fileName) {
    return 'Excluir $fileName? Isso remove o arquivo de backup armazenado e não pode ser desfeito.';
  }

  @override
  String backupDeleted(Object fileName) {
    return 'Backup excluído: $fileName';
  }

  @override
  String backupDeleteFailed(Object error) {
    return 'Não foi possível excluir backup: $error';
  }

  @override
  String get creatingSafetySnapshot => 'Criando snapshot de segurança...';

  @override
  String autoBackupCreated(Object fileName) {
    return 'Snapshot criado: $fileName';
  }

  @override
  String backupLocationFailed(Object error) {
    return 'Não foi possível atualizar local do backup: $error';
  }

  @override
  String get backupImportCreatedAt => 'Criado';

  @override
  String get backupImportSourceVersion => 'Versão de origem';

  @override
  String get backupImportFlavor => 'Build';

  @override
  String get backupLegacyFormat => 'Backup legado (sem manifest)';

  @override
  String get restoreInProgress => 'Restaurando backup...';

  @override
  String get backupProgressPackingWorkspace => 'Empacotando workspace...';

  @override
  String get backupProgressPackingSettings => 'Empacotando configurações...';

  @override
  String get backupProgressPackingDatabase => 'Empacotando banco de dados...';

  @override
  String get backupProgressCompressing => 'Comprimindo...';

  @override
  String get backupProgressInspectingBackup => 'Inspecionando backup...';

  @override
  String get backupProgressPreparingRestore => 'Preparando restauração...';

  @override
  String get backupProgressStoppingBackgroundWork =>
      'Parando tarefas em segundo plano...';

  @override
  String get backupProgressRestoringSettings => 'Restaurando configurações...';

  @override
  String get backupProgressRestoringDatabase => 'Restaurando banco de dados...';

  @override
  String get backupProgressRestoringWorkspace => 'Restaurando workspace...';

  @override
  String get backupProgressRebuildingCache => 'Reconstruindo cache...';

  @override
  String get exportAsMarkdown => 'Exportar como Markdown';

  @override
  String get exportAsMarkdownDescription =>
      'Exporte registros do diário, notas de conhecimento e mídias referenciadas em um arquivo .zip portátil com arquivos Markdown.';

  @override
  String get exportMarkdownComplete => 'Exportação em Markdown concluída';

  @override
  String get exportMarkdownEmpty =>
      'Ainda não há registros do diário ou notas de conhecimento para exportar.';

  @override
  String exportMarkdownFailed(Object error) {
    return 'Falha ao exportar Markdown: $error';
  }

  @override
  String get exportMarkdownProgressScanningEntries =>
      'Lendo registros do diário...';

  @override
  String get exportMarkdownProgressScanningKnowledge =>
      'Lendo notas de conhecimento...';

  @override
  String get exportMarkdownProgressPackingArchive =>
      'Empacotando arquivo Markdown...';

  @override
  String get exportAsPdf => 'Exportar como PDF';

  @override
  String get exportAsPdfDescription =>
      'Gere um livro em PDF legível com os registros do seu diário para arquivar, imprimir ou compartilhar.';

  @override
  String get exportPdfDialogTitle => 'Exportar diário em PDF';

  @override
  String get exportPdfRangeAll => 'Todos os registros';

  @override
  String get exportPdfRangeLast30Days => 'Últimos 30 dias';

  @override
  String get exportPdfRangeThisYear => 'Este ano';

  @override
  String get exportPdfRangeCustom => 'Período personalizado';

  @override
  String get exportPdfStartDate => 'Data inicial';

  @override
  String get exportPdfEndDate => 'Data final';

  @override
  String get exportPdfAction => 'Exportar PDF';

  @override
  String get exportPdfComplete => 'Exportação em PDF concluída';

  @override
  String get exportPdfEmpty =>
      'Nenhum registro do diário encontrado no período selecionado.';

  @override
  String exportPdfFailed(Object error) {
    return 'Falha ao exportar PDF: $error';
  }

  @override
  String get exportPdfProgressScanningEntries => 'Lendo registros do diário...';

  @override
  String get exportPdfProgressCompilingPdf => 'Gerando livro em PDF...';

  @override
  String get exportPdfProgressWritingFile => 'Salvando arquivo PDF...';

  @override
  String get dataStorage => 'Armazenamento de dados';

  @override
  String get dataStorageDescriptionAndroid =>
      'Escolha uma pasta personalizada para armazenar seu workspace. Os dados permanecem quando você reinstala o app.';

  @override
  String get dataStorageDescriptionIOS =>
      'Ative o iCloud para sincronizar seu workspace entre dispositivos e manter os dados após reinstalar o app.';

  @override
  String get storageLocationApp => 'Armazenamento do app';

  @override
  String get storageLocationAppDesc =>
      'Os dados são armazenados dentro do app e serão removidos ao desinstalar.';

  @override
  String get storageLocationCustom =>
      'Armazenamento do dispositivo (pasta personalizada)';

  @override
  String get storageLocationCustomDesc =>
      'Armazene dados em uma pasta escolhida por você. Os dados persistem após reinstalação se a pasta permanecer.';

  @override
  String get storageLocationICloud => 'Armazenar no iCloud';

  @override
  String get storageLocationICloudDesc =>
      'Sincronize seu workspace entre dispositivos Apple. Os dados permanecem após reinstalar.';

  @override
  String storageLocationCurrent(Object location) {
    return 'Atual: $location';
  }

  @override
  String get icloudRequiresCapability =>
      'Entre no iCloud e ative o iCloud Drive para usar armazenamento iCloud.';

  @override
  String get loadingFromICloud => 'Restaurando dados do iCloud…';

  @override
  String get switchingToICloud => 'Alternando para armazenamento iCloud…';

  @override
  String get switchingStorage => 'Alternando armazenamento…';

  @override
  String get storageSwitchFailed =>
      'Não foi possível alterar o local de armazenamento. Seu armazenamento atual foi mantido.';

  @override
  String get customFolderAccessDenied =>
      'Não é possível ler ou escrever nesta pasta. Conceda permissão de armazenamento ou escolha outro local.';

  @override
  String get configured => 'Configurado';

  @override
  String get apiKeyNotSet => 'API Key não definida — toque para configurar';

  @override
  String get aiGeneratedLabel => 'Gerado por AI';

  @override
  String sourceTraceWithCount(Object count) {
    return 'RASTRO DE FONTE ($count)';
  }

  @override
  String get deleteAccount => 'Excluir conta';

  @override
  String get deleteAccountDesc =>
      'Excluir permanentemente todos os dados locais e redefinir o app.';

  @override
  String get deleteAccountBusySubtitle =>
      'Aguardando tarefas em segundo plano terminarem...';

  @override
  String get deleteAccountConfirmTitle => 'Excluir conta?';

  @override
  String get deleteAccountConfirmMessage =>
      'Isso excluirá permanentemente todos os seus dados, incluindo cartões de timeline, base de conhecimento, gravações e configurações. Esta ação não pode ser desfeita.';

  @override
  String deleteAccountTypeName(Object name) {
    return 'Digite \"$name\" para confirmar';
  }

  @override
  String get deleteAccountTypeHint =>
      'Digite seu nome de usuário para confirmar';

  @override
  String get deleteAccountInProgress =>
      'Aguardando tarefas em segundo plano para excluir sua conta...';

  @override
  String get deleteAccountNotRemovedHint =>
      'Seus dados ainda não foram removidos.';

  @override
  String get clearTokenInProgress =>
      'Aguardando tarefas em segundo plano para limpar o usuário...';

  @override
  String get clearTokenNotClearedHint =>
      'Sua sessão atual ainda não foi encerrada.';

  @override
  String get backgroundTasksStillRunningError =>
      'Algumas tarefas em segundo plano ainda estão em andamento. Tente novamente em instantes.';

  @override
  String get workspaceTeardownGenericError =>
      'Não foi possível concluir a operação agora. Tente novamente em instantes.';

  @override
  String get llmConsentTitle => 'Consentimento de compartilhamento de dados';

  @override
  String llmConsentMessage(Object provider) {
    return 'Para ativar recursos AI, Segunda Mente precisa enviar seus dados para $provider para processamento. Isso inclui:\n\n• Texto que você digita (notas, transcrições de voz)\n• Metadados de fotos e texto extraído (OCR)\n• Resumos de saúde e fitness\n• Conteúdo de cartões de timeline\n\nSeus dados são enviados diretamente do seu dispositivo para $provider. Segunda Mente não armazena nem retransmite seus dados por qualquer outro servidor.\n\nRevise a política de privacidade de $provider para saber como eles lidam com seus dados.\n\nVocê concorda em enviar seus dados para $provider para processamento AI?';
  }

  @override
  String get llmConsentAgree => 'Concordo';

  @override
  String get llmConsentDecline => 'Recusar';

  @override
  String get customAgents => 'Agentes personalizados';

  @override
  String get noCustomAgents => 'Nenhum agente personalizado configurado.';

  @override
  String get deleteAgent => 'Excluir agente';

  @override
  String deleteAgentConfirm(Object name) {
    return 'Excluir agente personalizado \"$name\"?';
  }

  @override
  String get deleted => 'Excluído';

  @override
  String get saved => 'Salvo';

  @override
  String get newAgent => 'Novo agente';

  @override
  String get editAgent => 'Editar agente';

  @override
  String get agentName => 'Nome do agente';

  @override
  String get agentNameHint => 'my-custom-agent';

  @override
  String get agentNameRequired => 'Obrigatório';

  @override
  String get agentNameInvalid => 'Somente letras, dígitos e hifens';

  @override
  String get agentNameExists => 'Nome já existe';

  @override
  String get hostAgentType => 'Tipo de agente host';

  @override
  String get skillDirectory => 'Diretório de skill';

  @override
  String get skillDirInvalid =>
      'Deve ser um caminho relativo (sem / inicial ou ..)';

  @override
  String get workingDirectory => 'Diretório de trabalho (opcional)';

  @override
  String get workingDirectoryHint => 'Deixe vazio para o padrão do workspace';

  @override
  String get llmConfig => 'Configuração LLM';

  @override
  String get eventType => 'Tipo de evento';

  @override
  String get executionMode => 'Modo de execução';

  @override
  String get executionModeAsync => 'Assíncrono';

  @override
  String get executionModeSync => 'Síncrono';

  @override
  String get dependsOn => 'Depende de';

  @override
  String get dependsOnHint => 'Selecione dependências';

  @override
  String get priority => 'Prioridade';

  @override
  String get maxRetries => 'Máx. tentativas';

  @override
  String get systemPromptLabel => 'System Prompt (opcional)';

  @override
  String get systemPromptHint =>
      'Instruções adicionais anexadas ao prompt do agente host';

  @override
  String get eventSerializer => 'Serializador de evento';

  @override
  String get eventSerializerDefault => 'Padrão (XML)';

  @override
  String get enabledLabel => 'Ativado';

  @override
  String get skillsManagement => 'Gerenciamento de skills';

  @override
  String get skillsManagementEmpty => 'Ainda não há skills';

  @override
  String get skillsUnsavedLabel => 'Não salvo';

  @override
  String get skillsUserNotFound =>
      'Nenhuma sessão de usuário ativa encontrada. Entre e tente novamente.';

  @override
  String get skillsDirectoryLoadFailed =>
      'Não foi possível carregar esta pasta de skills.';

  @override
  String get skillsFileLoadFailed =>
      'Não foi possível ler este arquivo de skill.';

  @override
  String get downloadSkill => 'Baixar skill';

  @override
  String get downloading => 'Baixando...';

  @override
  String get downloadSuccess => 'Skill baixada com sucesso';

  @override
  String downloadFailed(Object error) {
    return 'Download falhou: $error';
  }

  @override
  String get deleteConfirm => 'Confirmar exclusão';

  @override
  String deleteConfirmMessage(String name) {
    return 'Tem certeza de que deseja excluir \"$name\"?';
  }

  @override
  String get invalidUrl => 'Digite uma URL válida';

  @override
  String get urlHint => 'https://example.com/skill.zip';

  @override
  String get newFolder => 'Nova pasta';

  @override
  String get newFile => 'Novo arquivo';

  @override
  String get folderName => 'Nome da pasta';

  @override
  String get fileName => 'Nome do arquivo';

  @override
  String get nameRequired => 'Nome é obrigatório';

  @override
  String get nameInvalid => 'Nome não pode conter / ou ..';

  @override
  String createFailed(Object error) {
    return 'Criação falhou: $error';
  }

  @override
  String get fileContent => 'Conteúdo do arquivo';

  @override
  String get saveSuccess => 'Salvo com sucesso';

  @override
  String downloadToCurrentDir(String dir) {
    return 'O zip será extraído para o diretório atual: $dir';
  }

  @override
  String get privacyPolicy => 'Política de privacidade';

  @override
  String get privacyPolicyDesc => 'Como Segunda Mente lida com seus dados';

  @override
  String get llmAuthError =>
      'Falha na autenticação API. Verifique sua configuração LLM em Configurações.';

  @override
  String get llmBadRequestError =>
      'A solicitação foi rejeitada pelo provedor LLM. O formato da entrada pode não ser suportado pelo modelo atual.';

  @override
  String get llmRateLimitError =>
      'Limite de taxa da API excedido. Tente novamente mais tarde.';

  @override
  String get llmServerError =>
      'Serviço LLM temporariamente indisponível. Tente novamente mais tarde.';

  @override
  String get llmNetworkError =>
      'Falha na conexão de rede. Verifique sua conexão com a internet.';

  @override
  String get llmUnknownError =>
      'Ocorreu um erro inesperado ao processar seu conteúdo.';

  @override
  String get llmErrorDialogTitle => 'Processamento falhou';

  @override
  String get goToModelConfig => 'Ir para Configurações';

  @override
  String get speechModelDownloadTitle => 'Baixar modelo de fala';

  @override
  String speechModelDownloadDesc(Object sizeMB) {
    return 'É necessário baixar o modelo uma vez (~${sizeMB}MB).\n\nDepois de baixado, a transcrição roda inteiramente no dispositivo.';
  }

  @override
  String get speechModelStartDownload => 'Iniciar download';

  @override
  String get speechModelDownloading => 'Baixando modelo...';

  @override
  String get speechModelConnecting => 'Conectando...';

  @override
  String get speechModelExtracting => 'Extraindo modelo...';

  @override
  String speechModelDownloadProgressMb(Object downloadedMB, Object totalMB) {
    return '$downloadedMB / $totalMB MB';
  }

  @override
  String get speechModelDownloadErrorTitle => 'Falha no download';

  @override
  String get speechModelDownloadNetworkError =>
      'Não foi possível baixar o modelo de fala. Verifique sua conexão com a internet e tente novamente, ou mude para transcrição na nuvem em Configurações.';

  @override
  String get speechModelDownloadCorruptError =>
      'O arquivo do modelo de fala baixado está incompleto ou corrompido. Tente baixar novamente ou mude para transcrição na nuvem em Configurações.';

  @override
  String get speechModelDownloadGenericError =>
      'Não foi possível preparar o modelo de fala agora. Tente novamente ou mude para transcrição na nuvem em Configurações.';

  @override
  String get voiceRecordingStartFailed =>
      'Não foi possível iniciar a gravação de voz. Tente novamente.';

  @override
  String get speechModelMissingHint =>
      'O modelo de fala local não está baixado. Baixe em Configurações > Transcrição no aparelho, ou desligue essa opção para transcrever pelo ChatGPT.';

  @override
  String get speechModelReady => 'Modelo de fala baixado e pronto.';

  @override
  String get speechModelMissing =>
      'Modelo de fala não baixado. Sem ele, o microfone não transcreve.';

  @override
  String speechModelDownloadButton(Object sizeMB) {
    return 'Baixar modelo (~$sizeMB MB)';
  }

  @override
  String get deleteSpeechModel => 'Excluir modelo de fala';

  @override
  String get confirmDeleteSpeechModelMessage =>
      'Excluir os arquivos do modelo local de reconhecimento de fala baixado? Eles serão baixados novamente na próxima vez que local speech-to-text for usado.';

  @override
  String get speechModelDeletedSuccess =>
      'Arquivos do modelo de fala excluídos';

  @override
  String get speechModelNotDownloaded =>
      'Nenhum arquivo de modelo de fala baixado encontrado';

  @override
  String speechModelDeleteFailed(Object error) {
    return 'Falha ao excluir arquivos do modelo de fala: $error';
  }

  @override
  String get speechModelDeleteError =>
      'Não foi possível excluir o modelo de fala. Tente novamente.';

  @override
  String get speechTranscribing => 'Reconhecendo...';

  @override
  String get speechNoResult => 'Nenhuma fala detectada';

  @override
  String get useLocalSpeechToTextTitle => 'Transcrição no aparelho';

  @override
  String get chatBubbleTitle => 'Bolha do chat';

  @override
  String get chatBubbleDescription =>
      'Mantenha um atalho flutuante para conversar sobre outros apps.';

  @override
  String get chatBubblePosted =>
      'Se a bolha ainda não apareceu, toque no ícone de bolha na notificação ou permita as bolhas nas configurações do Android.';

  @override
  String get chatBubbleNotifications =>
      'Permita as notificações para ativar a bolha.';

  @override
  String get chatBubbleOpenSettings => 'Configurações do Android';

  @override
  String get chatBubbleError =>
      'Não foi possível alterar a bolha. Tente de novo.';

  @override
  String get useLocalSpeechToTextDesc =>
      'Ligado: o Whisper turbo transcreve em português no aparelho, sem enviar o áudio. Baixe o modelo abaixo. Desligado: o áudio vai direto para o ChatGPT (ou para o modelo da nuvem configurado).';

  @override
  String get pendingAiProcessingHint => 'Configure o modelo AI para processar';

  @override
  String get demoWelcome =>
      'Boas-vindas à Segunda Mente!\nVeja três formas de registrar, organizar e reencontrar seus momentos.';

  @override
  String get demoTapAdd => 'Toque aqui para criar seu primeiro registro';

  @override
  String get demoTapSend => 'Toque para enviar seu primeiro registro';

  @override
  String get demoTapCard => 'Toque para ver como AI organizou seu registro';

  @override
  String get demoDetailHint =>
      'Este é o detalhe do seu registro organizado pela AI. Explore e depois volte para continuar a tour.';

  @override
  String get demoTapInsight => 'Toque para ver insights gerados por AI';

  @override
  String get demoTapKnowledge =>
      'Veja seus arquivos de conhecimento organizados automaticamente';

  @override
  String get demoDone => 'Comece a registrar sua vida.';

  @override
  String get demoStartTour => 'Começar';

  @override
  String get demoGetStarted => 'Começar';

  @override
  String get demoSkip => 'Pular';

  @override
  String get demoPrefillText =>
      'Olá Segunda Mente! Este é meu primeiro registro 🎉';

  @override
  String get visionBadge => 'Visão';

  @override
  String get notMultimodalHint =>
      'Segunda Mente depende de capacidades multimodais de modelo para análise de mídia. Se seus registros contêm imagens, confirme que o modelo configurado suporta entrada de imagem.';

  @override
  String get defaultModelPrefix => 'Padrão';

  @override
  String get recommendedBadge => 'Recomendado';

  @override
  String get readOnlyBadge => 'CHAT';

  @override
  String get switchCompanion => 'Trocar companheiro';

  @override
  String get personaChatInputHint => 'Digite uma mensagem...';

  @override
  String get personaChatWelcomeTitle => 'Vamos conversar?';

  @override
  String get personaChatWelcomeHint => 'Escreva uma mensagem para começar.';

  @override
  String get personaChatThinking => 'Pensando...';

  @override
  String get today => 'Hoje';

  @override
  String get tomorrow => 'Amanhã';

  @override
  String get yesterday => 'Ontem';

  @override
  String get showInsightTextTitle =>
      'Mostrar comentário de insight da Segunda Mente';

  @override
  String get showInsightTextDesc =>
      'Se deve mostrar o insight da Segunda Mente como comentário fixado na seção de comentários do detalhe do cartão.';

  @override
  String get enableCharacterCommentTitle =>
      'Comentário automático de personagem';

  @override
  String get enableCharacterCommentDesc =>
      'Personagens comentam automaticamente em novos registros.';

  @override
  String get maxCommentCharactersTitle => 'Máximo de personagens comentando';

  @override
  String get maxCommentCharactersDesc =>
      'Quantas personas podem participar e responder ao vivo em cada registro quando for pertinente. O padrão permite até 15 vozes.';

  @override
  String replyTo(String name) {
    return 'Responder a $name';
  }

  @override
  String get cdnSignalsComments => 'Nova resposta recebida';

  @override
  String get cdnSignalsInsight => 'Novo insight gerado';

  @override
  String get cdnSignalsBoth => 'Nova resposta e insight';

  @override
  String get untitledCard => 'Cartão sem título';

  @override
  String get locationContextTitle => 'Contexto de localização';

  @override
  String get locationContextDescription =>
      'Contexto da cidade e bairro atuais para chat com agente';

  @override
  String get locationContextAttachTitle => 'Anexar localização atual ao chat';

  @override
  String get locationContextAttachDesc =>
      'Usa GPS do dispositivo e reverse geocoding para fornecer cidade, distrito e bairro ao agente.';

  @override
  String get reverseGeocodingProvider => 'Provedor de reverse geocoding';

  @override
  String get contextGranularity => 'Granularidade do contexto';

  @override
  String get granularityCity => 'Cidade';

  @override
  String get granularityDistrict => 'Distrito';

  @override
  String get granularityNeighborhood => 'Bairro';

  @override
  String get granularityStreet => 'Rua';

  @override
  String get granularityFullAddress => 'Candidato de endereço completo';

  @override
  String get locationFreshness => 'Atualidade da localização';

  @override
  String minutesShort(int minutes) {
    return '$minutes minutos';
  }

  @override
  String get oneHour => '1 hora';

  @override
  String get testCurrentLocation => 'Testar localização atual';

  @override
  String locationTestFailed(String error) {
    return 'Falhou: $error';
  }

  @override
  String get locationDebugGps => 'GPS';

  @override
  String get locationDebugReverseGeocode => 'Etapa reverse geocode';

  @override
  String get locationDebugProvider => 'Provedor';

  @override
  String get locationDebugAgentContext => 'Contexto do agente';

  @override
  String get locationDebugSource => 'Fonte';

  @override
  String get locationDebugAddressSummary => 'Resumo do endereço';

  @override
  String get locationDebugFullAddress => 'Endereço completo';

  @override
  String get locationDebugCoordinates => 'Coordenadas';

  @override
  String get locationDebugAccuracy => 'Precisão';

  @override
  String get locationDebugReason => 'Motivo';

  @override
  String get locationDebugOk => 'OK';

  @override
  String get locationDebugUnavailable => 'indisponível';

  @override
  String get locationDebugInjected => 'injetado';

  @override
  String get locationDebugNotInjected => 'não injetado';

  @override
  String get locationStatusUpdatedAt => 'Atualizado';

  @override
  String get locationStatusSuccessTitle => 'Localização atual pronta';

  @override
  String get locationStatusSuccessBody =>
      'Segunda Mente pode anexar este resumo de localização quando o contexto for relevante.';

  @override
  String get locationStatusApproximateTitle => 'Apenas localização aproximada';

  @override
  String get locationStatusApproximateBody =>
      'A precisão parece estar em nível de cidade ou área. Você pode continuar usando, ou ativar Precise Location nas configurações do sistema para um contexto mais estreito.';

  @override
  String get locationStatusServiceDisabledTitle =>
      'Localização do sistema desligada';

  @override
  String get locationStatusServiceDisabledBody =>
      'Segunda Mente usa apenas o GPS do dispositivo e não inferirá localização por rede ou IP. No Android, abra Location settings; no iOS, ative Settings > Privacy & Security > Location Services.';

  @override
  String get locationStatusPermissionDeniedTitle =>
      'Permissão de localização necessária';

  @override
  String get locationStatusPermissionDeniedBody =>
      'Permita que Segunda Mente use localização durante testes ou quando o contexto de localização for necessário. Always access não é solicitado.';

  @override
  String get locationStatusPermissionForeverTitle =>
      'Permissão de localização bloqueada';

  @override
  String get locationStatusPermissionForeverBody =>
      'Abra as configurações do app e permita localização para Segunda Mente. No iOS, While Using the App é suficiente.';

  @override
  String get locationStatusDisabledTitle => 'Contexto de localização desligado';

  @override
  String get locationStatusDisabledBody =>
      'Ative o switch acima e salve quando quiser que Segunda Mente anexe a localização do dispositivo ao contexto do agente.';

  @override
  String get locationStatusGeocodeUnavailableTitle =>
      'GPS funciona, mas a busca de endereço falhou';

  @override
  String get locationStatusGeocodeUnavailableBody =>
      'Segunda Mente tem coordenadas, mas não injetará contexto apenas de GPS no agente. Verifique o provedor de reverse geocoding e tente novamente.';

  @override
  String get locationStatusUnavailableTitle => 'Localização indisponível';

  @override
  String get locationStatusUnavailableBody =>
      'Verifique serviços de localização do sistema e permissão do app, depois teste novamente.';

  @override
  String get allowLocationPermissionButton => 'Permitir localização';

  @override
  String get openAppSettingsButton => 'Abrir configurações do app';

  @override
  String get openLocationSettingsButton => 'Abrir configurações de localização';

  @override
  String get locationSettingsOpenFailed =>
      'Não foi possível abrir configurações do sistema.';

  @override
  String locationActionFailed(String error) {
    return 'Ação de localização falhou: $error';
  }

  @override
  String get settingsSearchPlaceholder => 'Buscar configurações...';

  @override
  String get settingsSearchEmpty =>
      'Nenhuma configuração correspondente encontrada';

  @override
  String get importCharacterCard => 'Importar Character Card';

  @override
  String get firstMessageLabel => 'Primeira mensagem';

  @override
  String get firstMessageHint =>
      'Saudação enviada na primeira conversa (opcional)';

  @override
  String get systemPromptOverrideLabel => 'Override de System Prompt';

  @override
  String get systemPromptOverrideHint =>
      'Substituir system prompt padrão (avançado, opcional)';

  @override
  String get postHistoryInstructionsLabel => 'Instruções pós-histórico';

  @override
  String get postHistoryInstructionsHint =>
      'Instruções injetadas depois do histórico de chat e antes da resposta (opcional)';

  @override
  String get mesExampleLabel => 'Exemplos de mensagens';

  @override
  String get mesExampleHint =>
      'Diálogos exemplo mostrando estilo do personagem (opcional)';

  @override
  String get worldBookTitle => 'World Book';

  @override
  String get worldBookSubtitle =>
      'Conhecimento de fundo injetado quando palavras-chave são acionadas';

  @override
  String get characterMemoryTitle => 'Memória do personagem';

  @override
  String get characterMemorySubtitle =>
      'Dinâmicas de relacionamento e memórias de interação entre personagem e usuário';

  @override
  String get addTooltip => 'Adicionar';

  @override
  String get constantBadge => 'Constante';

  @override
  String worldEntryFallbackName(Object index) {
    return 'Entrada $index';
  }

  @override
  String keywordsPrefix(Object keys) {
    return 'Palavras-chave: $keys';
  }

  @override
  String memoryFallbackName(Object index) {
    return 'Memória $index';
  }

  @override
  String get addWorldEntry => 'Adicionar entrada do World Book';

  @override
  String get editWorldEntry => 'Editar entrada do World Book';

  @override
  String get commentTitleLabel => 'Comentário / título';

  @override
  String get entryDescriptionHint => 'Descrição da entrada (opcional)';

  @override
  String get triggerKeywordsLabel => 'Palavras-chave de acionamento';

  @override
  String get triggerKeywordsHint => 'Separadas por vírgula, ex.: magic, spell';

  @override
  String get contentLabel => 'Conteúdo';

  @override
  String get worldEntryContentHint =>
      'Conhecimento de fundo injetado quando palavras-chave acionam';

  @override
  String get enabledCheckbox => 'Ativado';

  @override
  String get addMemory => 'Adicionar memória';

  @override
  String get editMemory => 'Editar memória';

  @override
  String get memoryLabelField => 'Rótulo';

  @override
  String get memoryLabelHint => 'Identificador único, ex.: preferência de nome';

  @override
  String get memoryContentHint => 'Conteúdo da memória';

  @override
  String get salienceLabel => 'Saliência: ';

  @override
  String get labelCannotBeEmpty => 'O rótulo não pode ficar vazio';

  @override
  String importSuccess(Object name) {
    return '$name importado com sucesso';
  }

  @override
  String importFailed(Object error) {
    return 'Importação falhou: $error';
  }

  @override
  String get supportedFormats => 'Formatos suportados';

  @override
  String get tavernImportDescription =>
      '• Cartões de personagem SillyTavern V2 (.json)\n• Imagens PNG com cartões embutidos (.png)\n\nCampos como persona, world book etc. serão mapeados automaticamente para o formato de personagem da Segunda Mente.';

  @override
  String get pickCharacterFile => 'Escolher arquivo de personagem';

  @override
  String get repickFile => 'Escolher outro arquivo';

  @override
  String get personaSettingSection => 'Persona';

  @override
  String get systemPromptSection => 'System Prompt';

  @override
  String worldEntriesCount(Object count) {
    return 'World Book: $count entradas';
  }

  @override
  String fileLabel(Object filename) {
    return 'Arquivo: $filename';
  }

  @override
  String conflictWarning(Object names) {
    return 'Já existe personagem com o mesmo nome: $names. A importação criará um novo personagem sem sobrescrever os existentes.';
  }

  @override
  String get setPrimaryCompanionTitle => 'Definir como companheiro principal';

  @override
  String get setPrimaryCompanionSubtitle =>
      'Definir automaticamente como seu companheiro principal após importar';

  @override
  String get confirmImport => 'Confirmar importação';

  @override
  String get chatBackground => 'Fundo do chat';

  @override
  String get chooseChatBackgroundImage => 'Escolher imagem de fundo';

  @override
  String get earlyUpdateSettingsTitle => 'Atualizações do app';

  @override
  String get earlyUpdateSettingsDesc =>
      'Procure uma versão Android mais nova no repositório público do GitHub e baixe o APK correspondente.';

  @override
  String get earlyUpdateUnsupported =>
      'Atualizações estão disponíveis apenas nas builds Android Stable e Early.';

  @override
  String get earlyUpdateAutoCheckTitle =>
      'Verificar atualizações automaticamente';

  @override
  String get earlyUpdateAutoCheckDesc =>
      'Verificar na inicialização no máximo uma vez a cada 12 horas.';

  @override
  String get earlyUpdateWifiOnlyTitle => 'Baixar somente no Wi-Fi';

  @override
  String get earlyUpdateWifiOnlyDesc =>
      'Pular downloads de atualização usando dados móveis.';

  @override
  String get earlyUpdateAutoInstallTitle => 'Baixar e instalar automaticamente';

  @override
  String get earlyUpdateAutoInstallDesc =>
      'Quando uma nova build for encontrada, baixe-a e abra automaticamente o instalador do Android.';

  @override
  String get earlyUpdateCheckNow => 'Verificar agora';

  @override
  String get earlyUpdateChecking => 'Verificando releases do GitHub...';

  @override
  String get earlyUpdateSkippedMobile =>
      'Ignorado porque downloads somente por Wi-Fi estão ativados.';

  @override
  String get earlyUpdateNoUpdate =>
      'Você já está na versão compatível mais recente.';

  @override
  String earlyUpdateFound(Object version) {
    return 'A versão $version está disponível.';
  }

  @override
  String get earlyUpdateDownloadAndInstall => 'Baixar e instalar';

  @override
  String get earlyUpdateDownloadInProgress => 'Baixando atualização...';

  @override
  String earlyUpdateDownloadingPercent(Object percent) {
    return 'Baixando atualização: $percent%';
  }

  @override
  String get earlyUpdateDownloadReadyToInstall =>
      'Pacote de atualização baixado. Pronto para instalar.';

  @override
  String get earlyUpdateInstallDownloadedPackage => 'Instalar pacote baixado';

  @override
  String get earlyUpdateClearDownloadedPackage => 'Limpar pacote baixado';

  @override
  String get earlyUpdateClearDownloadedPackageSuccess =>
      'Pacote de atualização baixado limpo.';

  @override
  String get earlyUpdateInstallStarted => 'Instalador Android aberto.';

  @override
  String get earlyUpdateInstallPermissionRequired =>
      'Permita que Segunda Mente instale apps desconhecidos, depois toque em baixar e instalar novamente.';

  @override
  String earlyUpdateLastChecked(Object time) {
    return 'Última verificação: $time';
  }

  @override
  String earlyUpdateCheckFailed(Object error) {
    return 'Falha ao verificar atualização: $error';
  }

  @override
  String get earlyUpdateDialogTitle => 'Atualização do app disponível';

  @override
  String get earlyUpdateReleaseNotes => 'Notas da versão';

  @override
  String get dismissAllNotifications => 'Limpar tudo';

  @override
  String get dismissByType => 'Limpar por tipo';

  @override
  String get dismissTypeSystemAction => 'Lembretes e eventos';

  @override
  String get dismissTypeClarification => 'Esclarecimentos';

  @override
  String get dismissTypeCardUpdate => 'Atualizações de cartões';

  @override
  String dismissedCount(Object count) {
    return '$count limpos';
  }

  @override
  String get dataImportTitle => 'Importar arquivos';

  @override
  String get dataImportSettingsDescription =>
      'Traga arquivos antigos para a Segunda Mente e depois decida se quer organizá-los.';

  @override
  String get dataImportDescription =>
      'Escolha anotações antigas, registros exportados, documentos ou arquivos ZIP. A Segunda Mente salva uma cópia primeiro e não altera os arquivos originais. Depois você decide se quer ajuda da Segunda Mente para organizar tudo.';

  @override
  String get dataImportSelectFiles => 'Escolher arquivos para importar';

  @override
  String get dataImportImporting => 'Salvando arquivos...';

  @override
  String get dataImportQueueing => 'Enfileirando processamento...';

  @override
  String get dataImportInProgressNotice =>
      'Aguarde a conclusão da importação ou do enfileiramento em andamento.';

  @override
  String get dataImportSuccess => 'Arquivos salvos na Segunda Mente';

  @override
  String get dataImportOnlyStored =>
      'Arquivos salvos. Nenhuma organização iniciada.';

  @override
  String get dataImportQueued =>
      'A Segunda Mente organizará esta importação em segundo plano.';

  @override
  String get dataImportProcessTitle => 'Organizar esta importação?';

  @override
  String dataImportProcessPrompt(Object count) {
    return 'Você importou $count arquivos. Escolha se a Segunda Mente deve organizá-los agora ou apenas manter os originais.';
  }

  @override
  String get dataImportProcessKnowledgeBase =>
      'Organizar na base de conhecimento';

  @override
  String get dataImportProcessKnowledgeBaseDesc =>
      'Ideal para documentos, notas, material de projetos e referências. A Segunda Mente extrairá informações úteis e as agrupará para uso futuro.';

  @override
  String get dataImportProcessTimelineCards =>
      'Criar registros da linha do tempo';

  @override
  String get dataImportProcessTimelineCardsDesc =>
      'Ideal para diários, conversas, histórico de atividades e exportações antigas. A Segunda Mente transformará conteúdo com data em registros quando fizer sentido.';

  @override
  String get dataImportImpactNone =>
      'A Segunda Mente manterá apenas estes arquivos originais. Nenhuma organização por IA será iniciada.';

  @override
  String get dataImportImpactKnowledgeBase =>
      'A Segunda Mente lerá estes arquivos e organizará informações úteis de longo prazo na base de conhecimento. Ele não criará registros da linha do tempo de forma proativa.';

  @override
  String get dataImportImpactTimelineCards =>
      'A Segunda Mente lerá estes arquivos e criará registros da linha do tempo para eventos ou históricos com data quando apropriado. Ele não organizará a base de conhecimento de forma proativa.';

  @override
  String get dataImportImpactBoth =>
      'A Segunda Mente tentará criar registros da linha do tempo e organizar informações reutilizáveis na base de conhecimento. É a melhor opção para um arquivo pessoal completo.';

  @override
  String get dataImportFinish => 'Apenas salvar';

  @override
  String get noImages => 'Sem imagens';

  @override
  String get noMessages => 'Sem mensagens';

  @override
  String get sketchContent => 'Conteúdo do esboço';

  @override
  String get emptyFolder => 'Pasta vazia';

  @override
  String get usernameAlreadyTaken => 'Nome de usuário já em uso';

  @override
  String get registrationFailed => 'Falha no cadastro';

  @override
  String get loginFailed => 'Falha no login';

  @override
  String get paymentCreationFailed => 'Não foi possível iniciar o pagamento';

  @override
  String get completePayment => 'Concluir pagamento';

  @override
  String get commentReplyToYou => 'Você';

  @override
  String get commentAuthorUser => 'Usuário';

  @override
  String get commentAuthorAi => 'IA';

  @override
  String get authorizationCancelled => 'Autorização cancelada';

  @override
  String timelineWeekNumberLabel(Object week) {
    return 'Semana $week';
  }

  @override
  String get timelineWeekLabel => 'Semana';

  @override
  String get eventCardDefaultTitle => 'Evento';

  @override
  String get memoryNoLongTermYet => 'Ainda não há memórias de longo prazo.';

  @override
  String get memoryNoRecentBuffer => 'Não há memórias recentes no buffer.';

  @override
  String get memoryGeneralSubject => 'Geral';

  @override
  String get debugging => 'Depuração';

  @override
  String get agentStates => 'Estados do agente';

  @override
  String get logLevel => 'Nível: ';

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
    return 'Agendado: $date';
  }

  @override
  String taskCompletedLabel(Object date) {
    return 'Concluído: $date';
  }

  @override
  String get oauthCouldNotLaunchBrowser =>
      'Não foi possível abrir o navegador para OAuth';

  @override
  String get authorizationTimedOut => 'Autorização expirada';

  @override
  String get sendLeavesDeviceTitle => 'Este texto sai do telefone';

  @override
  String get noTimestampsFound => 'Nenhum timestamp encontrado';

  @override
  String get pdfImportUnsupported => 'PDF não é importado';

  @override
  String get importTranscriptFile => 'Importar transcrição';

  @override
  String get openSessionReport => 'Abrir relatório';

  @override
  String get sessionReportTitle => 'Relatório da sessão';

  @override
  String get reportKindFree => 'Livre';

  @override
  String get reportKindMeeting => 'Reunião';

  @override
  String get reportKindBrainstorm => 'Brainstorm';

  @override
  String get reportKindJournal => 'Diário';

  @override
  String get reportKindStudy => 'Estudo';

  @override
  String get reportKindCustom => 'Personalizado';

  @override
  String get reportCustomName => 'Nome do relatório';

  @override
  String get reportGenerate => 'Gerar rascunho';

  @override
  String get reportGenerateModel => 'Gerar com o modelo';

  @override
  String get reportModelFallback =>
      'O modelo não respondeu de forma válida; usei o rascunho local.';

  @override
  String get reportModelConfirmBody =>
      'O texto desta sessão será enviado ao modelo configurado para organizar o relatório. Nada é enviado sem a sua confirmação.';

  @override
  String get reportConfidenceHigh =>
      'Confiança alta: citação exata, com responsável e prazo informados';

  @override
  String get reportConfidenceMedium =>
      'Confiança média: citação exata, mas falta responsável ou prazo';

  @override
  String get reportConfidenceLow =>
      'Confiança baixa: a citação é curta demais para provar o item';

  @override
  String reportDuplicateOf(Object id) {
    return 'Possível duplicata de $id. Nada foi removido; você decide.';
  }

  @override
  String get reportAmbiguousDueTitle => 'Data não é exata';

  @override
  String reportAmbiguousDueBody(Object due) {
    return 'O prazo \"$due\" não é uma data exata. Confirmar a tarefa assim mesmo ou voltar e editar?';
  }

  @override
  String get reportAmbiguousDueConfirm => 'Confirmar assim';

  @override
  String get todoTitle => 'Lista de tarefas';

  @override
  String get todoTabToday => 'Hoje';

  @override
  String get todoTabUpcoming => 'Próximas';

  @override
  String get todoTabOverdue => 'Atrasadas';

  @override
  String todoOverdueTabSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Atrasadas, $count tarefas',
      one: 'Atrasadas, $count tarefa',
    );
    return '$_temp0';
  }

  @override
  String get todoTabAll => 'Todas';

  @override
  String get todoEmptyAll => 'Nenhuma tarefa ainda.';

  @override
  String get todoPhotoFromGallery => 'Escolher foto da galeria';

  @override
  String get todoPhotoFromCamera => 'Tirar foto';

  @override
  String get todoPhotoOpen => 'Abrir foto';

  @override
  String get todoPhotoRemove => 'Remover foto';

  @override
  String todoPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '$count foto',
    );
    return '$_temp0';
  }

  @override
  String get todoPhotoSaveFailed => 'Não foi possível salvar a foto.';

  @override
  String get todoTabCompleted => 'Concluídas';

  @override
  String get todoSearchHint => 'Buscar em todas as tarefas';

  @override
  String get todoSearchResultsHeader => 'Resultados da busca';

  @override
  String todoSearchResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '# tarefas em todas as abas',
      one: '# tarefa em todas as abas',
    );
    return '$_temp0';
  }

  @override
  String get todoSearchStart => 'Digite para buscar em todas as tarefas.';

  @override
  String get todoNoResults => 'Nenhum item combina com a busca.';

  @override
  String get todoPriorityFilterTitle => 'Filtrar por prioridade';

  @override
  String get todoFilterAll => 'Todas as prioridades';

  @override
  String get todoFilterClear => 'Limpar filtro';

  @override
  String get todoPriorityLabel => 'Prioridade';

  @override
  String get todoPriorityLow => 'Baixa';

  @override
  String get todoPriorityNormal => 'Normal';

  @override
  String get todoPriorityHigh => 'Alta';

  @override
  String get todoPriorityUrgent => 'Urgente';

  @override
  String get todoStatusToday => 'Hoje';

  @override
  String get todoStatusUpcoming => 'Próxima';

  @override
  String get todoStatusOverdue => 'Atrasada';

  @override
  String get todoStatusCompleted => 'Concluída';

  @override
  String get todoStatusNoDate => 'Sem data';

  @override
  String get todoUndatedSection => 'Sem data';

  @override
  String get todoEmptyToday => 'Nenhuma tarefa para hoje.';

  @override
  String get todoEmptyUpcoming => 'Nenhuma tarefa próxima.';

  @override
  String get todoLoadFailed => 'Não foi possível carregar as tarefas.';

  @override
  String get todoDeleted => 'Tarefa excluída';

  @override
  String get todoUndo => 'Desfazer';

  @override
  String get cardTasksTitle => 'Tarefas deste registro';

  @override
  String get cardTasksNoDate => 'sem data';

  @override
  String cardTasksAddButton(int count) {
    return 'Adicionar $count ao Todo';
  }

  @override
  String get cardTasksCheckOne => 'Marque uma tarefa';

  @override
  String get cardTasksNotNow => 'Agora não';

  @override
  String cardTasksInTodo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tarefas no Todo',
      one: '1 tarefa no Todo',
    );
    return '$_temp0';
  }

  @override
  String get cardTasksOpen => 'Abrir';

  @override
  String cardTasksAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tarefas adicionadas',
      one: '1 tarefa adicionada',
    );
    return '$_temp0';
  }

  @override
  String get todoSeriesActive => 'Série ativa';

  @override
  String todoSeriesNext(Object date) {
    return 'Próxima: $date';
  }

  @override
  String get todoTaskActions => 'Ações da tarefa';

  @override
  String get todoSubtasksTitle => 'Subtarefas';

  @override
  String get todoSubtaskHint => 'Nova subtarefa';

  @override
  String get todoSubtaskAdd => 'Adicionar subtarefa';

  @override
  String get todoSubtaskRemove => 'Remover subtarefa';

  @override
  String get todoMarkDone => 'Concluir tarefa';

  @override
  String get todoReopenTask => 'Reabrir tarefa';

  @override
  String get todoAdd => 'Adicionar tarefa';

  @override
  String get todoEdit => 'Editar tarefa';

  @override
  String get todoTextHint => 'O que precisa ser feito';

  @override
  String get todoSave => 'Salvar';

  @override
  String get todoProposalHeading => 'Proposta de tarefa';

  @override
  String get todoProposalReview => 'Revisar e adicionar';

  @override
  String get todoProposalReviewTitle => 'Revisar proposta de tarefa';

  @override
  String get todoProposalConfirm => 'Confirmar e adicionar';

  @override
  String get todoProposalDateUnclear =>
      'A IA não conseguiu resolver essa data.';

  @override
  String get todoProposalTimeUnclear =>
      'A IA não conseguiu resolver esse horário.';

  @override
  String get todoProposalUseNoDate => 'Manter sem data';

  @override
  String get todoProposalUseNoTime => 'Manter sem horário';

  @override
  String get todoProposalDateMustResolve =>
      'Escolha uma data ou confirme que a tarefa ficará sem data.';

  @override
  String get todoProposalTimeMustResolve =>
      'Escolha um horário ou confirme que a tarefa ficará sem horário.';

  @override
  String get todoProposalNoDate => 'Sem data definida';

  @override
  String get todoProposalAdded => 'Adicionada ao Todo.';

  @override
  String get todoProposalDeleted =>
      'Esta proposta já gerou uma tarefa que foi excluída.';

  @override
  String get todoProposalSaveFailed =>
      'Não foi possível adicionar a tarefa. Tente novamente.';

  @override
  String todoProposalAlertHint(int minutes) {
    return 'Aviso padrão: $minutes min antes';
  }

  @override
  String get todoAlarmChannelName => 'Lembretes de tarefas';

  @override
  String get todoAlarmChannelDescription =>
      'Avisos com horário definido para as tarefas do Todo.';

  @override
  String get todoAlarmNotificationTitle => 'Lembrete de tarefa';

  @override
  String todoAlarmNotificationBody(String task, String time) {
    return '$task · horário $time';
  }

  @override
  String get todoAlarmSnoozeAction => 'Adiar 10 min';

  @override
  String get todoAlarmCompleteAction => 'Concluir';

  @override
  String get todoAlarmOpenAction => 'Abrir';

  @override
  String get todoAlarmNotificationsDenied =>
      'As notificações de tarefas estão desativadas. Ative-as para receber avisos.';

  @override
  String get todoAlarmExactDenied =>
      'Os alarmes exatos estão desativados. Os avisos não são garantidos.';

  @override
  String get todoAlarmBothDenied =>
      'Notificações e alarmes exatos estão desativados. Os avisos não são garantidos.';

  @override
  String get todoAlarmUnavailable =>
      'Não foi possível verificar as permissões. Os avisos não são garantidos.';

  @override
  String get todoAlarmConfigure => 'Configurar';

  @override
  String todoLegacyFileDamaged(String fileName) {
    return 'O arquivo antigo de tarefas estava danificado e foi guardado como $fileName.';
  }

  @override
  String get todoOpenSource => 'Fonte';

  @override
  String get todoSourceChanged =>
      'O relatório mudou; confira a fonte antes de usar esta cópia.';

  @override
  String get todoAddFromReport => 'Adicionar à lista de tarefas';

  @override
  String get todoAdded => 'Adicionado à lista de tarefas';

  @override
  String exportSavedTo(String path) {
    return 'Salvo em $path';
  }

  @override
  String get documentCitationYou => 'seu comentário';

  @override
  String documentCitationFrom(String name) {
    return 'comentário de $name';
  }

  @override
  String get reportUnconfirmed => 'Não confirmado';

  @override
  String get reportApproved => 'Confirmado';

  @override
  String get reportDiscarded => 'Descartado';

  @override
  String get reportApprove => 'Confirmar item';

  @override
  String get reportDiscard => 'Descartar';

  @override
  String get reportEdit => 'Editar';

  @override
  String get reportEditTextLabel => 'Texto do item';

  @override
  String get reportEditAssigneeLabel => 'Responsável';

  @override
  String get reportEditDueLabel => 'Prazo';

  @override
  String get reportEditReasonHint => 'Motivo da alteração (opcional)';

  @override
  String get reportRevisionsTitle => 'Histórico de revisões';

  @override
  String get reportRevisionsEmpty =>
      'Nenhuma revisão registrada para esta sessão';

  @override
  String get reportRevisionFieldText => 'Texto modificado';

  @override
  String get reportRevisionFieldStatus => 'Status modificado';

  @override
  String get reportRevisionReasonLabel => 'Motivo';

  @override
  String get reportSourceTitle => 'Trecho de origem';

  @override
  String get reportSearchHint => 'Buscar itens';

  @override
  String get reportDefinitiveTask => 'Tarefa definitiva';

  @override
  String get reportSectionSummary => 'Resumo';

  @override
  String get reportSectionIdea => 'Ideias';

  @override
  String get reportSectionOpportunity => 'Oportunidades';

  @override
  String get reportSectionDecision => 'Decisões';

  @override
  String get reportSectionTask => 'Tarefas';

  @override
  String get reportSectionFollowUp => 'Encaminhamentos';

  @override
  String get reportSectionQuestion => 'Dúvidas';

  @override
  String get reportExportMarkdown => 'Markdown';

  @override
  String get reportExportPdf => 'PDF';

  @override
  String get reportExportDocx => 'DOCX';

  @override
  String get exportPdfNotTagged =>
      'O PDF não é marcado para leitores de tela. Use DOCX ou Markdown para leitura assistiva.';

  @override
  String get exportPdfDraft => 'PDF rascunho';

  @override
  String get reportImagesTitle => 'Imagens anexadas por você';

  @override
  String get reportImagesDisclaimer =>
      'Estas imagens são referências visuais; não comprovam itens do relatório.';

  @override
  String get reportImagesUnavailable =>
      'Nenhuma imagem relacionada disponível.';

  @override
  String reportImageSource(Object index, Object timestamp) {
    return 'Origem: mensagem $index $timestamp';
  }

  @override
  String get addToCalendarFailed =>
      'Nenhum app de agenda conseguiu abrir o novo evento.';

  @override
  String get addAttachment => 'Anexar';

  @override
  String get attachGallery => 'Galeria';

  @override
  String get attachNoVisionWarning =>
      'O modelo escolhido para o chat pode não ler imagens. Escolha um modelo com visão em Modelos e serviços AI, ou a foto será ignorada.';

  @override
  String get attachPdf => 'PDF';

  @override
  String get attachAudio => 'Áudio';

  @override
  String get openSourceLicenses => 'Licenças';

  @override
  String get licenseLegalese =>
      'Software livre sob a GPL-3.0. Fork do Memex (github.com/memex-lab/memex). Código-fonte: github.com/playertwo1/segundamente.';

  @override
  String get navMenu => 'Menu';

  @override
  String get navTimeline => 'Linha do tempo';

  @override
  String get navKnowledge => 'Conhecimento';

  @override
  String get navToday => 'Hoje';

  @override
  String get navTasks => 'Tarefas';

  @override
  String get navJournal => 'Diário';

  @override
  String get navInbox => 'Caixa';

  @override
  String get horizonteTodayGreeting => 'Bom te ver por aqui';

  @override
  String get horizonteTodaySubtitle => 'Sua visão tranquila do dia.';

  @override
  String get horizonteTodayShortcutsLabel => 'ACESSO RÁPIDO';

  @override
  String get horizonteTodayOpenJournal => 'Abrir diário';

  @override
  String get horizonteTodayOpenTasks => 'Ver tarefas';

  @override
  String get horizonteTodayOpenCalendar => 'Abrir agenda';

  @override
  String get horizonteInboxFilterUnread => 'Não lidos';

  @override
  String get horizonteInboxFilterPersonas => 'Personas';

  @override
  String get horizonteInboxFilterPc => 'PC';

  @override
  String get horizonteInboxEmptyUnread =>
      'Tudo em dia por aqui. Nenhum item não lido agora.';

  @override
  String get horizonteInboxEmptyPersonas =>
      'Nenhuma atualização de persona ainda.';

  @override
  String get horizonteInboxEmptyPc => 'Nada vindo do seu PC agora.';

  @override
  String get horizonteOrbitSyncInProgress => 'Sincronização em andamento';

  @override
  String get tagTreeTitle => 'Tags';

  @override
  String get tagTreeEmpty =>
      'Nenhuma tag ainda. Marque um registro com area/projeto para ver a árvore.';

  @override
  String get navChat => 'Conversar';

  @override
  String get navProfile => 'Perfil e configurações';

  @override
  String get chatWithSegundaMente => 'Conversar com a Segunda Mente';

  @override
  String get captureButtonLabel => 'Registrar';

  @override
  String get lockUnlockTitle => 'Desbloquear a Segunda Mente';

  @override
  String get lockConfirmIdentity =>
      'Confirme sua identidade para ver seus registros.';

  @override
  String get lockUseBiometrics => 'Usar biometria';

  @override
  String get lockUsePin => 'Usar PIN';

  @override
  String get lockEnterPin => 'Digite seu PIN';

  @override
  String lockWrongPin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'PIN incorreto · $count tentativas restantes',
      one: 'PIN incorreto · $count tentativa restante',
    );
    return '$_temp0';
  }

  @override
  String get lockForgotPin => 'Esqueci meu PIN';

  @override
  String get lockForgotPinTitle => 'O PIN não tem recuperação';

  @override
  String get lockForgotPinBody =>
      'Por segurança, o PIN não pode ser redefinido por aqui. Com a biometria ativa, entre por ela e troque o PIN em Configurações. Sem biometria, só limpar os dados do aplicativo no Android devolve o acesso, e isso apaga os registros locais (restaure um backup depois).';

  @override
  String get lockTempBlockedTitle => 'Acesso temporariamente bloqueado';

  @override
  String get lockTempBlockedBody =>
      'Tente novamente em instantes para proteger seus registros.';

  @override
  String lockAvailableIn(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Acesso volta a ficar disponível em $seconds segundos',
      one: 'Acesso volta a ficar disponível em $seconds segundo',
    );
    return '$_temp0';
  }

  @override
  String get lockDeleteDigit => 'Apagar dígito';

  @override
  String get lockBack => 'Voltar';

  @override
  String get locationContextSubtitle =>
      'Use uma área aproximada para dar contexto aos seus registros.';

  @override
  String get locationTestingTitle => 'Buscando uma posição aproximada…';

  @override
  String get locationTestingHint => 'Isso pode levar alguns segundos.';

  @override
  String get locationCancelTest => 'Cancelar teste';

  @override
  String get locationTestAgain => 'Testar novamente';

  @override
  String get locationTestResultTitle => 'Resultado do teste';

  @override
  String get locationApproxNote =>
      'A localização aproximada é usada apenas como contexto quando ativada.';

  @override
  String get locationOsmLine => 'Mapa e busca: OpenStreetMap';

  @override
  String get activityMenu => 'Atividade';

  @override
  String get activityHeading => 'Atividade em segundo plano';

  @override
  String get activityUpdatedNow => 'Atualizada agora';

  @override
  String get activitySectionRunning => 'Em execução';

  @override
  String get activitySectionFailed => 'Com erro';

  @override
  String activityStartedAgo(Object elapsed) {
    return 'iniciado há $elapsed';
  }

  @override
  String activityRetryProgress(int count, int max) {
    return 'Tentativa $count de $max';
  }

  @override
  String get activityFailedBody => 'Não foi possível concluir.';

  @override
  String get activityEmptyTitle => 'Nenhuma atividade recente';

  @override
  String get activityEmptyBody =>
      'Quando a Segunda Mente organizar registros, você verá o andamento aqui.';

  @override
  String get activityBackToTimeline => 'Voltar à linha do tempo';

  @override
  String get activityLoadFailed => 'Não foi possível carregar a atividade.';

  @override
  String get activityTaskAddRecord => 'Organizar registro';

  @override
  String get activityTaskChat => 'Responder na conversa';

  @override
  String get activityTaskComment => 'Gerar comentário';

  @override
  String get activityTaskCharacter => 'Atividade do personagem';

  @override
  String get activityTaskOther => 'Tarefa em segundo plano';

  @override
  String get sendReviewTitle => 'Revisar antes de enviar';

  @override
  String get sendNothingWithoutConfirm =>
      'Nada será enviado sem sua confirmação.';

  @override
  String get sendBack => 'Voltar';

  @override
  String get sendNow => 'Enviar agora';

  @override
  String get globalSearchTitle => 'Buscar';

  @override
  String get globalSearchHint => 'Buscar em tudo';

  @override
  String get globalSearchRecent => 'Buscas recentes';

  @override
  String get globalSearchClearRecent => 'Limpar recentes';

  @override
  String get globalSearchResults => 'Resultados';

  @override
  String globalSearchCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count registros',
      one: '$count registro',
    );
    return '$_temp0';
  }

  @override
  String get globalSearchGroupCards => 'Cartões';

  @override
  String get globalSearchGroupKnowledge => 'Conhecimento';

  @override
  String get globalSearchNoResults => 'Nenhum registro encontrado';

  @override
  String get globalSearchNoResultsHint =>
      'Tente outros termos ou confira a escrita.';

  @override
  String get globalSearchClearQuery => 'Limpar busca';

  @override
  String get globalSearchOpen => 'Buscar';

  @override
  String get globalSearchFilterAll => 'Todos';

  @override
  String get globalSearchFilterTimeline => 'Timeline';

  @override
  String get globalSearchFilterKnowledge => 'Conhecimento';

  @override
  String get globalSearchFilterHasPhoto => 'Com foto';

  @override
  String get globalSearchFilterHasAudio => 'Com áudio';

  @override
  String get globalSearchFilterLast7Days => '7 dias';

  @override
  String get globalSearchFilterLast30Days => '30 dias';

  @override
  String get globalSearchFilterThisYear => 'Este ano';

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
  String get globalSearchFilterTagSheetTitle => 'Filtrar por tags';

  @override
  String get globalSearchFilterTagEmpty => 'Nenhuma tag disponível ainda.';

  @override
  String get globalSearchFilterClearAll => 'Limpar tudo';

  @override
  String get globalSearchFilterClearFilters => 'Limpar filtros';

  @override
  String globalSearchFilterActiveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count filtros ativos',
      one: '$count filtro ativo',
    );
    return '$_temp0';
  }

  @override
  String get globalSearchFilterNoResultsHint =>
      'Nenhum registro corresponde aos filtros ativos. Limpe os filtros para ver todos os resultados.';

  @override
  String get globalSearchFilterGroupSemantics => 'Filtros de busca';

  @override
  String knowledgeReaderMeta(int minutes) {
    return 'Conhecimento · Markdown · $minutes min';
  }

  @override
  String get knowledgeReaderShare => 'Compartilhar';

  @override
  String demoStepProgress(int step) {
    return 'Etapa $step de 3';
  }

  @override
  String get demoContinue => 'Continuar';

  @override
  String get guides => 'Guias';

  @override
  String get noGuidesSaved => 'Nenhum guia salvo';

  @override
  String get userGuideTitle => 'Guia de uso';

  @override
  String get selectedFiles => 'Arquivos selecionados';

  @override
  String get plainTextFile => 'Arquivo de texto · TXT';

  @override
  String get reorderInsights => 'Reordenar';

  @override
  String get insightEmptyTitle => 'Ainda não há insights';

  @override
  String get insightEmptyBody =>
      'Os insights surgem aqui sozinhos, conforme você salva registros e o app encontra padrões entre eles.';

  @override
  String get insightAnalyzeNow => 'Analisar agora';

  @override
  String get insightAnalyzing => 'Analisando seus registros…';

  @override
  String get insightAnalyzeFailed => 'Não foi possível pedir a análise.';

  @override
  String insightRunNoPattern(Object when, Object reason) {
    return 'Última análise, $when: nenhum padrão sustentado por dois registros. $reason';
  }

  @override
  String insightRunTooFew(Object when, Object count, Object min) {
    return 'Última análise, $when: ainda há poucos registros para comparar ($count de $min).';
  }

  @override
  String insightRunNoModel(Object when) {
    return 'Última análise, $when: nenhum modelo configurado.';
  }

  @override
  String insightRunNoRecord(Object when) {
    return 'Última análise, $when: nenhum registro legível para analisar.';
  }

  @override
  String insightRunSaved(Object when) {
    return 'Última análise, $when: gerou insights.';
  }

  @override
  String insightRunFailed(Object when) {
    return 'Última análise, $when: não terminou. Tente de novo.';
  }

  @override
  String get insightMapNoData =>
      'Este insight ainda não tem locais para mostrar.';

  @override
  String get viewActivity => 'Ver atividade';

  @override
  String get pdfSendTitle => 'Enviar o PDF para ler?';

  @override
  String pdfSendBody(Object name) {
    return '\"$name\" sai do celular e vai para o modelo de conversa que você configurou, que copia o texto de cada página. O original fica guardado aqui e nada é enviado antes de você confirmar.';
  }

  @override
  String get pdfSendButton => 'Enviar PDF';

  @override
  String pdfLargeBody(Object size) {
    return 'Este arquivo tem $size MB e pode demorar e custar mais. Enviar mesmo assim?';
  }

  @override
  String get pdfReading => 'Lendo o PDF…';

  @override
  String get pdfNoText =>
      'Este PDF não tem texto selecionável (parece escaneado). Nada foi guardado.';

  @override
  String get pdfModelCannotRead =>
      'O modelo ativo não lê PDF. Use o ChatGPT (Codex) nas configurações.';

  @override
  String get importingTranscript => 'Importando transcrição…';

  @override
  String get transcriptImportFailed =>
      'Não foi possível guardar esta transcrição.';

  @override
  String get markdownFileType => 'Arquivo Markdown';

  @override
  String sharePosterFormat(Object format) {
    return 'Formato atual: $format';
  }

  @override
  String sharePosterBranding(Object state) {
    return 'Marca: $state';
  }

  @override
  String get sharePosterVisible => 'exibida';

  @override
  String get sharePosterHidden => 'oculta';

  @override
  String get sharedFromMemex => 'Compartilhado pela Segunda Mente';

  @override
  String get voiceStart => 'Gravar áudio';

  @override
  String get voiceStop => 'Parar e transcrever';

  @override
  String get voiceRecording => 'Gravando… toque no microfone para parar';

  @override
  String get voiceTranscribing => 'Transcrevendo…';

  @override
  String get voiceMicDenied =>
      'Sem permissão para usar o microfone. Ative-a nas configurações do aplicativo.';

  @override
  String get voiceNothingHeard => 'Não entendi nenhuma fala. Tente de novo.';

  @override
  String get youLabel => 'Você';

  @override
  String routineStreakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias seguidos',
      one: '$count dia seguido',
    );
    return '$_temp0';
  }

  @override
  String get topicsTitle => 'Tópicos e projetos';

  @override
  String get topicsEmpty =>
      'Nenhum tópico ainda. Crie um para juntar as sessões que andam juntas.';

  @override
  String get topicNew => 'Novo tópico';

  @override
  String get topicNameLabel => 'Nome';

  @override
  String get topicIsProject => 'É um projeto';

  @override
  String get topicKindProject => 'Projeto';

  @override
  String get topicKindTopic => 'Tópico';

  @override
  String get topicRename => 'Renomear';

  @override
  String get topicDeleteBody =>
      'O tópico é excluído. As sessões continuam como estão.';

  @override
  String get topicNameInvalid =>
      'Use um nome que não esteja vazio nem já usado.';

  @override
  String get topicSessionsEmpty =>
      'Nenhuma sessão ainda. Importe uma transcrição ou comece uma conversa antes.';

  @override
  String get topicSessionsHint =>
      'Marque as sessões que pertencem a este tópico.';

  @override
  String topicSessionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessões',
      one: '$count sessão',
      zero: 'nenhuma sessão',
    );
    return '$_temp0';
  }

  @override
  String get savedViewsTitle => 'Visões salvas';

  @override
  String get savedViewsEmpty =>
      'Nenhuma visão salva. Crie uma com as tags que o cartão precisa ter todas ao mesmo tempo.';

  @override
  String get savedViewNew => 'Nova visão';

  @override
  String get savedViewNameLabel => 'Nome da visão';

  @override
  String get savedViewPickTags =>
      'Marque as tags. O cartão precisa ter todas para aparecer.';

  @override
  String get savedViewInvalid =>
      'Use um nome que não esteja vazio nem já usado e marque ao menos uma tag.';

  @override
  String get savedViewNoTags =>
      'Nenhuma tag ainda. As tags aparecem depois que seus registros as recebem.';

  @override
  String get savedViewDeleteBody =>
      'A visão é excluída. Seus registros não são tocados.';

  @override
  String get glossaryTitle => 'Dicionário de termos';

  @override
  String get glossaryEmpty =>
      'Nenhum termo ainda. Cadastre nomes, siglas e produtos para os relatórios os escreverem certo.';

  @override
  String get glossaryAddLabel => 'Novo termo';

  @override
  String get glossaryAdd => 'Adicionar';

  @override
  String glossaryCount(int count, int max) {
    return '$count de $max termos';
  }

  @override
  String get glossaryRejected =>
      'Não adicionado: vazio, repetido, com mais de uma linha, maior que 60 caracteres ou lista cheia (50).';

  @override
  String get glossaryPreviewTitle => 'O que o modelo recebe';

  @override
  String get glossaryPreviewNone => 'Nada é acrescentado ao pedido.';

  @override
  String glossaryRemove(String term) {
    return 'Remover $term';
  }

  @override
  String get correctionsTitle => 'Revisar correções';

  @override
  String get correctionsEmpty =>
      'Nenhuma correção a propor. Cadastre nomes no dicionário de termos e eles são comparados com esta transcrição.';

  @override
  String get correctionsHint =>
      'Marque as trocas que quer. O arquivo original nunca muda; os relatórios novos leem o texto corrigido.';

  @override
  String get correctionsSave => 'Salvar correções';

  @override
  String get correctionsSaved => 'Correções salvas.';

  @override
  String get correctionsRefused =>
      'Uma correção não cabe mais no texto e não foi salva.';

  @override
  String get correctionsOpen => 'Revisar correções';

  @override
  String get linkPreviewTitle => 'Prévia de links';

  @override
  String get linkPreviewDesc =>
      'Desligada por padrão. Ligada, o app abre o endereço do link a partir deste aparelho para ler o título da página, então o site vê o seu endereço de rede. Endereços locais e privados são sempre recusados.';

  @override
  String get semanticSearchTitle => 'Busca por significado';

  @override
  String get semanticSearchDescription =>
      'Opcional. Baixa cerca de 127 MB uma vez. Depois, o texto e as buscas ficam neste aparelho; nada é enviado a um modelo.';

  @override
  String get semanticSearchStatusOff => 'Desligada';

  @override
  String semanticSearchStatusDownloading(int percent) {
    return 'Baixando modelo local... $percent%';
  }

  @override
  String get semanticSearchStatusReady =>
      'Modelo pronto. As buscas são processadas neste aparelho.';

  @override
  String get semanticSearchStatusError =>
      'Não foi possível preparar o modelo. Tente novamente.';

  @override
  String get semanticSearchDeleteModel => 'Apagar modelo baixado';

  @override
  String get propLink => 'Tem link';

  @override
  String get propTask => 'É tarefa';

  @override
  String get propOpenTask => 'Tarefa aberta';

  @override
  String get propCode => 'Tem código';

  @override
  String get savedViewPickProps => 'Ou marque o que o cartão precisa ser:';

  @override
  String get threadDocsSection => 'Documentos';

  @override
  String get threadDocCreate => 'Criar documento';

  @override
  String get threadDocCreateTitle => 'Criar um documento desta conversa?';

  @override
  String get threadDocCreateBody =>
      'Os comentários até agora e o texto do registro vão ao seu modelo de conversa. Nada é criado antes de você confirmar.';

  @override
  String get threadDocInstructionHint =>
      'O que deve ser? (proposta, resumo...)';

  @override
  String get threadDocInstructionDefault => 'Junte esta conversa num documento';

  @override
  String get threadDocPreparing => 'Preparando o documento...';

  @override
  String threadDocVersion(Object n) {
    return 'Versão $n';
  }

  @override
  String get threadDocByModel => 'Escrita pelo modelo';

  @override
  String get threadDocByUser => 'Editada por você';

  @override
  String threadDocWarnings(Object list) {
    return 'Citações que não foram conferidas: $list';
  }

  @override
  String get threadDocOriginDeleted => 'O registro original foi apagado.';

  @override
  String get threadDocRevise => 'Pedir uma mudança';

  @override
  String get threadDocReviseHint => 'ex.: mude só a conclusão';

  @override
  String get threadDocEdit => 'Editar à mão';

  @override
  String get threadDocContentLabel => 'Conteúdo do documento';

  @override
  String get threadDocSaveVersion => 'Salvar como nova versão';

  @override
  String get threadDocStale =>
      'O documento mudou enquanto você editava. Recarregue antes de salvar de novo.';

  @override
  String get threadDocExport => 'Exportar esta versão';

  @override
  String get threadDocDelete => 'Apagar documento';

  @override
  String get threadDocDeleteMessage =>
      'Apagar este documento e todas as versões? O registro não muda.';

  @override
  String get threadDocFailed => 'Não deu para concluir. Tente de novo.';

  @override
  String get threadDocRelatedFind => 'Buscar registros relacionados';

  @override
  String get threadDocRelatedNone => 'Nenhum registro relacionado.';

  @override
  String get threadDocRelatedNote =>
      'Só os registros marcados são enviados ao modelo.';

  @override
  String threadDocLargePdf(Object size) {
    return 'O PDF é grande ($size MB) e a IA ainda não o leu. Enviar pode demorar e custar.';
  }

  @override
  String get threadDocLargePdfSend => 'Enviar PDF ao modelo';

  @override
  String get threadDocKeepTitle => 'Este registro tem documentos';

  @override
  String threadDocKeepBody(Object count) {
    return '$count documento(s) foram feitos a partir deste registro. Manter, marcados como \"original apagado\", ou apagar junto?';
  }

  @override
  String get threadDocKeepYes => 'Manter documentos';

  @override
  String get threadDocKeepNo => 'Apagar junto';

  @override
  String get threadDocFromTextTitle => 'Criar um documento?';

  @override
  String get threadDocFromTextBody =>
      'Parece que você pediu um documento. Criar a partir desta conversa? Nada é enviado antes de você confirmar.';

  @override
  String get threadDocFromTextYes => 'Criar documento';

  @override
  String get threadDocFromTextNo => 'Só comentar';

  @override
  String get duplexTitle => 'Conversa por voz';

  @override
  String get duplexOpen => 'Abrir conversa por voz';

  @override
  String get duplexIntro =>
      'Você fala, o assistente responde em voz alta. Enquanto ele fala o microfone fica desligado; toque em Interromper para calar a resposta e voltar a falar. O áudio fica só na memória e não é gravado; o texto da conversa entra no histórico do chat. O assistente só consulta: não cria nem altera registros.';

  @override
  String get duplexRouteTranscriptionLocal => 'No aparelho';

  @override
  String get duplexRouteTranscriptionLocalDetail =>
      'O áudio não sai do telefone.';

  @override
  String get duplexRouteSpeech => 'Voz da resposta';

  @override
  String get duplexRouteSpeechValue => 'Voz do sistema Android';

  @override
  String get duplexRouteSpeechDetail =>
      'O texto da resposta é lido pelo mecanismo de voz configurado no telefone.';

  @override
  String get duplexStart => 'Iniciar conversa';

  @override
  String get duplexPause => 'Pausar';

  @override
  String get duplexResume => 'Retomar';

  @override
  String get duplexCancel => 'Encerrar';

  @override
  String get duplexStateIdle => 'Microfone desligado';

  @override
  String get duplexStateStarting => 'Abrindo o microfone…';

  @override
  String get duplexStateListening => 'Ouvindo — microfone ligado';

  @override
  String get duplexStateThinking =>
      'Pensando — microfone ligado, áudio descartado';

  @override
  String get duplexStateSpeaking => 'Falando — microfone desligado';

  @override
  String get duplexInterrupt => 'Interromper e falar';

  @override
  String get duplexStatePaused => 'Pausado — microfone desligado';

  @override
  String get duplexHeard => 'Você disse';

  @override
  String get duplexReply => 'Resposta';

  @override
  String get duplexErrorFailed =>
      'A conversa por voz parou por um erro. O microfone foi desligado.';

  @override
  String get todoShortcutsTitle => 'Atalhos do Todo';

  @override
  String get todoShortcutsDescription =>
      'Escolha os atalhos de dia e hora usados ao agendar uma tarefa.';

  @override
  String get todoShortcutsDaysTitle => 'Atalhos de dia';

  @override
  String get todoShortcutsTimesTitle => 'Atalhos de hora';

  @override
  String get todoShortcutsAlertTitle => 'Alerta padrão';

  @override
  String get todoShortcutsTimezone => 'Fuso horário';

  @override
  String get todoShortcutsTimezoneValue => 'America/Sao_Paulo';

  @override
  String get todoShortcutToday => 'Hoje';

  @override
  String get todoShortcutTomorrow => 'Amanhã';

  @override
  String get todoShortcutInThreeDays => 'Daqui a 3 dias';

  @override
  String get todoShortcutNextMonday => 'Semana que vem';

  @override
  String get todoNoTime => 'Sem horário: tarefa do dia, sem alarme.';

  @override
  String get todoTimeRequiresDate =>
      'Escolha uma data antes de definir um horário.';

  @override
  String get todoTimeInvalid => 'Digite o horário no formato HH:mm.';

  @override
  String get todoRepeatNone => 'Não repetir';

  @override
  String get todoRepeatDaily => 'Diariamente';

  @override
  String get todoRepeatWeekly => 'Semanalmente';

  @override
  String get todoRepeatMonthly => 'Mensalmente';

  @override
  String get todoMonthlyDayRule =>
      'Se o dia não existir no mês, use o último dia.';

  @override
  String get todoRepeatRequiresDate =>
      'Escolha um atalho de dia ou digite uma data válida para salvar uma tarefa recorrente.';

  @override
  String todoShortcutsAlertBefore(Object minutes) {
    return '$minutes min antes';
  }

  @override
  String get todoShortcutsAlertAtTime => 'No horário da tarefa';

  @override
  String get todoShortcutsLoadFailed =>
      'Não foi possível carregar os atalhos do Todo.';

  @override
  String get todoShortcutsSaveFailed =>
      'Não foi possível salvar os atalhos do Todo.';

  @override
  String get todoRetry => 'Tentar novamente';

  @override
  String get floatingOpenInApp => 'Abrir no app';

  @override
  String get floatingListening => 'Ouvindo';

  @override
  String get floatingListeningHint =>
      'A mensagem parte sozinha ao fim da fala.';

  @override
  String get floatingMicDenied => 'Sem permissão de microfone. Use o teclado.';

  @override
  String get floatingModelMissing =>
      'Baixe o modelo de voz para falar. Use o teclado por enquanto.';

  @override
  String get floatingListenFailed => 'Não deu para ouvir agora. Use o teclado.';

  @override
  String get floatingCaptureNoteTitle => 'Anotar';

  @override
  String get floatingCapturePhotoTitle => 'Foto';

  @override
  String get floatingCapturePasteTitle => 'Colar';

  @override
  String get floatingCaptureTextHint => 'Escreva o que guardar';

  @override
  String get floatingCapturePhotoTextHint => 'Texto opcional';

  @override
  String get floatingCaptureSave => 'Guardar';

  @override
  String get floatingCaptureCamera => 'Câmera';

  @override
  String get floatingCaptureGallery => 'Galeria';

  @override
  String get floatingCapturePasteEmpty =>
      'Nada para colar. Copie um texto e tente de novo.';

  @override
  String get floatingCaptureSaveFailed =>
      'Não deu para guardar agora. Tente de novo.';

  @override
  String get lumenPairingTitle => 'Pareamento com o Lumen';

  @override
  String get lumenPairingSubtitle =>
      'Vincule o celular ao Lumen no computador via QR Code';

  @override
  String get lumenPairingStatusUnpaired => 'Não pareado';

  @override
  String lumenPairingStatusPaired(String desktopName) {
    return 'Pareado com $desktopName';
  }

  @override
  String get lumenPairingStatusHintUnpaired =>
      'Escaneie o QR Code exibido em Configurações → Celular Android no Lumen ou cole o link de pareamento.';

  @override
  String get lumenPairingRelayLabel => 'Relay';

  @override
  String get lumenPairingLanHostLabel => 'Endereço LAN salvo';

  @override
  String get lumenPairingDeviceIdLabel => 'ID deste aparelho';

  @override
  String get lumenPairingScanQr => 'Escanear QR Code';

  @override
  String get lumenPairingPasteLink => 'Colar link de pareamento';

  @override
  String get lumenPairingRepair => 'Parear de novo';

  @override
  String get lumenPairingUnlink => 'Desvincular';

  @override
  String get lumenPairingPasteDialogTitle => 'Colar link de pareamento';

  @override
  String get lumenPairingPasteHint => 'coucou://pair?v=1&...';

  @override
  String get lumenPairingConfirm => 'Vincular';

  @override
  String get lumenPairingUnlinkConfirmTitle => 'Desvincular do Lumen?';

  @override
  String get lumenPairingUnlinkConfirmBody =>
      'A caixa de correio atual será revogada no relay e este aparelho deixará de sincronizar até ler um novo QR Code.';

  @override
  String get lumenPairingPairedSuccess => 'Pareado com o Lumen com sucesso.';

  @override
  String get lumenPairingUnlinkedSuccess =>
      'Aparelho desvinculado e caixa de correio revogada.';

  @override
  String get lumenPairingUnlinkedLocalOnlyWarning =>
      'Desvinculado neste aparelho. Não foi possível contatar o relay agora; use \'Parear de novo\' no PC se necessário.';

  @override
  String get lumenPairingInvalidQrError =>
      'Código ou link de pareamento inválido.';

  @override
  String get lumenPairingScannerTitle => 'Aponte a câmera para o QR do Lumen';

  @override
  String get lumenPairingLoading => 'Carregando estado do pareamento...';

  @override
  String get todoSyncSavedOnDevice => 'Salvo no aparelho';

  @override
  String get todoSyncSynced => 'Sincronizado';

  @override
  String get todoSyncSyncing => 'Sincronizando…';

  @override
  String get todoSyncError => 'Salvo no aparelho · erro ao sincronizar';

  @override
  String get todoSyncRevoked => 'Salvo no aparelho · pareamento revogado';

  @override
  String get todoSyncOffline => 'Salvo no aparelho · sem conexão';

  @override
  String todoSyncPendingChanges(int count) {
    return 'Salvo no aparelho · $count pendente(s) de sync';
  }

  @override
  String get todoSyncNowButton => 'Sincronizar agora';

  @override
  String todoSyncLastSuccess(String time) {
    return 'Último sync às $time';
  }

  @override
  String get todoConflictBannerTitle => 'Conflito de edição detectado';

  @override
  String get todoConflictBannerSubtitle =>
      'Esta tarefa foi editada aqui e no Lumen (PC). Escolha qual texto manter.';

  @override
  String get todoConflictLocalLabel => 'Neste aparelho';

  @override
  String get todoConflictRemoteLabel => 'No Lumen (PC)';

  @override
  String get todoConflictKeepLocal => 'Manter deste aparelho';

  @override
  String get todoConflictUseRemote => 'Usar do PC';

  @override
  String get todoTextRequired => 'Digite o que precisa ser feito.';

  @override
  String get todoFilterEmpty => 'Nenhuma tarefa com essa prioridade.';

  @override
  String get todoNewTask => 'Nova tarefa';

  @override
  String get todoEditorDate => 'Data';

  @override
  String get todoEditorTime => 'Hora';

  @override
  String get todoAlertNone => 'Sem alerta antecipado';

  @override
  String get todoAlertOneHourBefore => '1 hora antes';

  @override
  String get todoAlertOneDayBefore => '1 dia antes';

  @override
  String todoAlertHoursBefore(int hours) {
    return '$hours horas antes';
  }

  @override
  String get todoAlertCustom => 'Personalizado';

  @override
  String get todoAlertPageTitle => 'Alerta antecipado';

  @override
  String get todoAlertUnitMinutes => 'minutos';

  @override
  String get todoAlertUnitHours => 'horas';

  @override
  String get todoAlertDone => 'Pronto';

  @override
  String get todoInOneHour => 'Daqui a 1 hora';

  @override
  String get todoInTwoHours => 'Daqui a 2 horas';

  @override
  String get todoClearDate => 'Remover data';

  @override
  String get todoClearTime => 'Remover hora';

  @override
  String get todoClearText => 'Limpar texto';

  @override
  String get todoRepeatSummaryDaily => 'Todo dia';

  @override
  String todoRepeatSummaryWeekly(String days) {
    return 'Toda $days';
  }

  @override
  String todoRepeatSummaryWeeklyOne(String day) {
    return 'Todo $day';
  }

  @override
  String get todoRepeatSummaryMonthly => 'Todo mês';

  @override
  String get activeAssistantTitle => 'Assistente Ativo';

  @override
  String get activeAssistantMorningBriefing => 'Resumo da Manhã';

  @override
  String get activeAssistantAfternoonBriefing => 'Resumo da Tarde';

  @override
  String get activeAssistantSilenceToday => 'Silenciar hoje';

  @override
  String get activeAssistantClearSilence => 'Desativar silêncio';

  @override
  String get activeAssistantSilencedNotice =>
      'O assistente está silenciado no momento.';

  @override
  String get activeAssistantDismiss => 'Dispensar';

  @override
  String get activeAssistantSettingsTitle =>
      'Configurações do Assistente Ativo';

  @override
  String get activeAssistantSettingsDescription =>
      'Configure resumos, avisos de tarefas paradas e sugestões das personas.';

  @override
  String get activeAssistantMorningLabel => 'Resumo da manhã';

  @override
  String get activeAssistantAfternoonLabel => 'Resumo da tarde';

  @override
  String get activeAssistantStalledSection => 'Tarefas paradas';

  @override
  String activeAssistantStalledDays(int days) {
    return '${days}d parada';
  }

  @override
  String get activeAssistantStalledThresholdLabel =>
      'Dias até considerar uma tarefa parada';

  @override
  String get activeAssistantStalledDoToday => 'Fazer hoje';

  @override
  String get activeAssistantStalledSnooze => 'Adiar cobrança';

  @override
  String get activeAssistantPersonaSection => 'Sugestões das personas';

  @override
  String get activeAssistantPersonaSuggestionsLabel =>
      'Sugestões de tarefas pelas personas';

  @override
  String get activeAssistantPersonaDailyLimitLabel =>
      'Limite diário de sugestões';

  @override
  String get activeAssistantQuietHoursLabel => 'Horário de silêncio';

  @override
  String get activeAssistantQuietHoursStart => 'Início do silêncio';

  @override
  String get activeAssistantQuietHoursEnd => 'Fim do silêncio';

  @override
  String get activeAssistantOverdueGroup => 'Atrasadas';

  @override
  String get activeAssistantCommitmentsGroup => 'Compromissos de hoje';

  @override
  String get activeAssistantPrioritiesGroup => 'Prioridades';

  @override
  String get activeAssistantEmptyState =>
      'Tudo em dia! Sem resumos, tarefas paradas ou sugestões no momento.';

  @override
  String activeAssistantSummaryBanner(int count) {
    return '$count aviso(s) do assistente';
  }

  @override
  String get mediaLibraryTitle => 'Biblioteca de mídia';

  @override
  String get mediaLibrarySubtitle => 'Fotos, PDFs e áudios salvos';

  @override
  String get mediaLibraryFilterAll => 'Todos';

  @override
  String get mediaLibraryFilterPhotos => 'Fotos';

  @override
  String get mediaLibraryFilterPdfs => 'PDFs';

  @override
  String get mediaLibraryFilterAudios => 'Áudios';

  @override
  String get mediaLibrarySearchHint => 'Buscar por arquivo ou registro...';

  @override
  String get mediaLibraryEmpty => 'Nenhuma foto, PDF ou áudio salvo ainda.';

  @override
  String get mediaLibraryNoMatches =>
      'Nenhum item encontrado para esse filtro.';

  @override
  String get mediaLibraryOpenRecord => 'Abrir registro';

  @override
  String get mediaLibraryShare => 'Compartilhar';

  @override
  String mediaLibraryPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
    );
    return '$_temp0';
  }

  @override
  String mediaLibraryItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String activeAssistantStalledMany(int count) {
    return '$count tarefas paradas';
  }

  @override
  String get activeAssistantNotifPermissionHint =>
      'Os avisos do Assistente Ativo usam um canal próprio. Se estiverem bloqueados, ative as notificações nas configurações do Android. A lista de tarefas continua igual.';

  @override
  String get activeAssistantMissingItem =>
      'Esse aviso não está mais no Assistente Ativo. A lista foi aberta no lugar.';

  @override
  String get googleAgendaTitle => 'Google Agenda';

  @override
  String get googleAgendaCalendarName => 'principal';

  @override
  String get googleAgendaNotConfigured =>
      'O Google Agenda ainda não está configurado neste aparelho. O projeto do dono precisa autorizar este app Android. Essa configuração fica fora do repositório.';

  @override
  String get googleAgendaNotConnected => 'Não conectado.';

  @override
  String get googleAgendaReconnect => 'Reconecte o Google Agenda.';

  @override
  String get googleAgendaOffline => 'Sem conexão com o Google Agenda.';

  @override
  String get googleAgendaEmpty => 'Sem eventos.';

  @override
  String get googleAgendaConnect => 'Conectar';

  @override
  String get googleAgendaDisconnect => 'Desvincular';

  @override
  String get reminderDiagnosisTitle => 'Conferir lembretes';

  @override
  String get reminderNotificationsLabel => 'Notificações';

  @override
  String get reminderChannelLabel => 'Canal de lembretes de tarefas';

  @override
  String get reminderExactLabel => 'Alarmes exatos';

  @override
  String get reminderStateOn => 'Ligadas';

  @override
  String get reminderStateOff => 'Desligadas';

  @override
  String get reminderStateUnverified => 'Não foi possível verificar';

  @override
  String get reminderUnsupported =>
      'Este aparelho não mostra o estado do lembrete.';

  @override
  String get reminderGuideReady => 'Os lembretes podem ser agendados.';

  @override
  String get reminderGuideNotifications => 'Ligue as notificações deste app.';

  @override
  String get reminderGuideChannel => 'Ligue o canal Lembretes de tarefas.';

  @override
  String get reminderGuideExact =>
      'Ligue os alarmes exatos para um lembrete real tocar no horário.';

  @override
  String get reminderGuideApproximate =>
      'Os lembretes estão ativos em modo aproximado. Ligue os alarmes exatos para tocarem no horário.';

  @override
  String get reminderSyncFailed =>
      'A sincronização falhou. Uma tarefa só aparece como recebida se este celular já a tiver.';

  @override
  String get reminderOriginLocal => 'Tarefa local';

  @override
  String get reminderOriginReceived => 'Recebida do outro aparelho';

  @override
  String get reminderScheduleNone => 'Nenhum alarme agendado';

  @override
  String get reminderScheduleUnverified =>
      'Não foi possível verificar o alarme';

  @override
  String reminderScheduleAt(String time) {
    return 'Alarme agendado para $time';
  }

  @override
  String get reminderInTray => 'A notificação está na bandeja';

  @override
  String get reminderNotInTray => 'A notificação não está na bandeja';

  @override
  String get reminderTrayUnverified => 'Não foi possível verificar a bandeja';

  @override
  String get reminderTestButton => 'Testar lembrete';

  @override
  String get reminderTestCancel => 'Cancelar teste';

  @override
  String get reminderTestPosted =>
      'Aviso de teste publicado. Não é uma tarefa.';

  @override
  String get reminderTestBlocked =>
      'Aviso de teste bloqueado. Ligue as notificações e o canal Lembretes de tarefas.';

  @override
  String get reminderTestUnverified =>
      'Não foi possível verificar se o aviso de teste foi publicado.';

  @override
  String get reminderTestUnsupported =>
      'Este aparelho não oferece suporte a testes de lembrete.';

  @override
  String get reminderTestTitle => 'Teste de lembrete';

  @override
  String get reminderTestBody => 'Aviso sintético. Isto não é uma tarefa.';

  @override
  String get activeAssistantEditAction => 'Editar';

  @override
  String get todoNotificationCompleted => 'Tarefa concluída.';

  @override
  String get todoNotificationAlreadyCompleted =>
      'Essa tarefa já foi concluída.';

  @override
  String get todoNotificationUnavailable =>
      'Essa tarefa foi excluída ou não está mais disponível.';

  @override
  String get todoNotificationCompleteFailed =>
      'Não foi possível concluir a tarefa.';

  @override
  String get todoNotificationSnoozed => 'Lembrete adiado por 10 min.';

  @override
  String get todoNotificationSnoozeFailed =>
      'Não foi possível adiar o lembrete.';

  @override
  String get todoTodayTimedSection => 'Com horário';

  @override
  String get todoTodayUntimedSection => 'Sem horário';

  @override
  String get todoTodayReviewUndated => 'Revisar';

  @override
  String get todoUpcomingNextWeek => 'Próxima semana';

  @override
  String get todoUpcomingLaterSection => 'Mais adiante';

  @override
  String get todoUpcomingGoToday => 'Ir para Hoje';

  @override
  String get todoMoreMenuTooltip => 'Mais opções';

  @override
  String get todoFilterOriginLabel => 'Origem';

  @override
  String get todoFilterOriginAll => 'Todas as origens';

  @override
  String get todoFilterOriginSource => 'De registro';

  @override
  String get todoFilterOriginManual => 'Manual';

  @override
  String todoFilterEmptyDetail(String filters) {
    return 'Nenhuma tarefa corresponde ao filtro: $filters.';
  }

  @override
  String get todoStatusLabel => 'Estado';

  @override
  String get todoSourceOriginLabel => 'Origem';

  @override
  String todoTodayTabOverdueSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hoje, $count tarefas atrasadas',
      one: 'Hoje, $count tarefa atrasada',
    );
    return '$_temp0';
  }

  @override
  String todoTodayTabOverdueTotalSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hoje, $count tarefas atrasadas no total',
      one: 'Hoje, $count tarefa atrasada no total',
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
  String get todoDetailCompleteAction => 'Concluir';

  @override
  String get todoDetailReopenAction => 'Reabrir';

  @override
  String get todoDetailReopenFailed => 'Não foi possível reabrir a tarefa.';

  @override
  String get activeAssistantRescheduleTitle => 'Mover prazo para hoje?';

  @override
  String get activeAssistantRescheduleFromLabel => 'De';

  @override
  String get activeAssistantRescheduleToLabel => 'Para';

  @override
  String activeAssistantRescheduleChange(String from, String to) {
    return '$from → $to';
  }

  @override
  String get activeAssistantRescheduleConfirm => 'Mover para hoje';

  @override
  String get todoQuickMoreOptions => 'Mais opções';

  @override
  String get todoQuickDateChip => 'Data';

  @override
  String get todoQuickClearDate => 'Sem data';

  @override
  String todoQuickSuggestionApply(String date) {
    return 'Usar data: $date';
  }

  @override
  String get todoQuickSuggestionDismiss => 'Ignorar sugestão de data';

  @override
  String get todoEditorScheduleSection => 'Data e horário';

  @override
  String get todoEditorReminderSection => 'Lembrete';

  @override
  String get todoEditorRepeatSection => 'Repetição';

  @override
  String get todoEditorAdvancedSection => 'Opções avançadas';

  @override
  String get todoEditorAdvancedSummary => 'Prioridade e subtarefas';

  @override
  String todoAlertOccurrenceNote(String date) {
    return 'Válido para esta ocorrência ($date) e mantido nas próximas da série.';
  }

  @override
  String get activeAssistantPersonaSubtitle =>
      'Sugestões novas — nada entra nas suas tarefas até você confirmar.';

  @override
  String get activeAssistantSuggestionAccept => 'Aceitar';

  @override
  String get activeAssistantSuggestionIgnore => 'Ignorar';

  @override
  String get personaMessagesChannelName => 'Mensagens das personas';

  @override
  String get personaDailyNotificationNeutralBody =>
      'Você recebeu uma nova mensagem';

  @override
  String get personaDailyTitle => 'Mensagem diária';

  @override
  String get personaDailyDesc =>
      'Envia no máximo uma mensagem por dia em horário local aproximado. Usa texto neutro na tela bloqueada e não exige permissão de alarme exato.';

  @override
  String get personaDailyEnableLabel => 'Ativar mensagem diária';

  @override
  String get personaDailySenderLabel => 'Persona remetente';

  @override
  String get personaDailyTimeLabel => 'Horário local aproximado';

  @override
  String get personaDailyNoEnabledPersona =>
      'Ative pelo menos uma persona para usar a mensagem diária.';

  @override
  String get personaDailyTestButton => 'Testar aviso';

  @override
  String get personaDailyTestSent =>
      'Aviso de teste enviado no canal Mensagens das personas.';

  @override
  String get personaDailyTestBlocked =>
      'Não foi possível enviar o aviso de teste porque as notificações ou o canal estão bloqueados.';

  @override
  String get personaDailyPermissionExplanationTitle =>
      'Permitir avisos das personas?';

  @override
  String get personaDailyPermissionExplanationBody =>
      'As notificações servem apenas para avisar quando a persona escolhida enviar a mensagem diária. A permissão de alarme exato não é solicitada.';

  @override
  String get personaDailyPermissionAllow => 'Permitir avisos';

  @override
  String get personaDailyNotificationsBlocked =>
      'As notificações do Android estão desativadas para este app. Ative-as para receber a mensagem diária.';

  @override
  String personaDailyLastPosted(String date) {
    return 'Último aviso publicado em $date.';
  }

  @override
  String personaDailySavedNotNotified(String date) {
    return 'Mensagem salva na conversa em $date, mas o Android bloqueou a notificação.';
  }

  @override
  String get personaDailyNoDeliveryYet =>
      'Nenhuma mensagem diária registrada ainda.';

  @override
  String get personaDailyStateOffTitle => 'Rotina desligada';

  @override
  String get personaDailyStateOffDesc =>
      'O teste funciona sem ativar a rotina.';

  @override
  String get personaDailyStateNoPersonaTitle => 'Nenhuma persona disponível';

  @override
  String get personaDailyStatePermissionDeniedTitle => 'Permissão negada';

  @override
  String get personaDailyStateChannelBlockedTitle => 'Canal bloqueado';

  @override
  String personaDailyStateChannelBlockedDesc(String persona) {
    return 'O Android bloqueou os avisos de $persona.';
  }

  @override
  String personaDailyStateScheduledTitle(String time) {
    return 'Próximo envio às $time';
  }

  @override
  String personaDailyStateScheduledTodayDesc(String persona) {
    return '$persona vai escrever hoje.';
  }

  @override
  String personaDailyStateScheduledTomorrowDesc(String persona) {
    return '$persona vai escrever amanhã.';
  }

  @override
  String get personaDailyLastMessageLabel => 'Última mensagem';

  @override
  String get personaDailyTestHint => 'O teste envia um único aviso.';

  @override
  String personaDailyViewChat(String persona) {
    return 'Ver conversa com $persona';
  }

  @override
  String get personaDailyOpenAndroidSettings => 'Abrir ajustes do Android';

  @override
  String personaDailyStateUpdatedAnnouncement(String status) {
    return 'Estado de entrega atualizado: $status';
  }

  @override
  String get processingFailed => 'Falha no processamento';

  @override
  String get parsingYourRecord => 'Analisando seu registro...';

  @override
  String get unableToParseRecord => 'Não foi possível analisar seu registro.';

  @override
  String get attachedImageFallbackAlt => 'Imagem anexada';

  @override
  String get pauseAnimation => 'Pausar animação';

  @override
  String get resumeAnimation => 'Retomar animação';

  @override
  String get dismissBannerTooltip => 'Dispensar aviso';

  @override
  String get removeImageTooltip => 'Remover imagem';

  @override
  String get searchLogsTooltip => 'Buscar nos logs';

  @override
  String get showApiKeyTooltip => 'Mostrar chave de API';

  @override
  String get hideApiKeyTooltip => 'Ocultar chave de API';

  @override
  String get showSecretKeyTooltip => 'Mostrar chave secreta';

  @override
  String get hideSecretKeyTooltip => 'Ocultar chave secreta';

  @override
  String get toggleDropdownTooltip => 'Mostrar opções';

  @override
  String get playAudioTooltip => 'Reproduzir áudio';

  @override
  String get pauseAudioTooltip => 'Pausar áudio';

  @override
  String get clearSearchTooltip => 'Limpar busca';

  @override
  String get modelFallbackNoProviders => 'Nenhum provedor configurado';

  @override
  String get modelFallbackPrioritySheetTitle => 'Prioridade de Fallback';

  @override
  String get modelFallbackPrioritySheetSubtitle =>
      'Arraste para definir a ordem em que os modelos serão tentados em caso de falha.';

  @override
  String get modelFallbackToggleTitle => 'Fallback automático';

  @override
  String get modelFallbackToggleSubtitle =>
      'Se o provedor atual falhar (rate limit, offline, erro), tenta os outros automaticamente.';

  @override
  String get modelFallbackPriorityOrderTitle =>
      'Ordem de prioridade do fallback';

  @override
  String get knowledgeDirectoryLoadFailed =>
      'Não foi possível carregar esta pasta.';

  @override
  String get knowledgeFileLoadFailed =>
      'Não foi possível carregar este arquivo.';

  @override
  String get memoryLoadFailed => 'Não foi possível carregar a memória.';

  @override
  String get tagTreeLoadFailed => 'Não foi possível carregar as etiquetas.';

  @override
  String get savedViewsLoadFailed =>
      'Não foi possível carregar as visualizações salvas.';

  @override
  String get topicsLoadFailed => 'Não foi possível carregar os tópicos.';

  @override
  String get glossaryLoadFailed => 'Não foi possível carregar o glossário.';

  @override
  String get reportRevisionsLoadFailed =>
      'Não foi possível carregar o histórico de revisões.';

  @override
  String get locationSearchSemanticLabel => 'Buscar local';

  @override
  String get locationSearchLoading => 'Buscando locais...';

  @override
  String get locationSearchEmpty => 'Nenhum local encontrado para esta busca.';

  @override
  String get locationSearchError =>
      'Não foi possível buscar locais. Verifique sua conexão e tente novamente.';

  @override
  String get clearSearchAction => 'Limpar';

  @override
  String get personaWeeklyMetricsTitle => 'Métricas semanais das personas';

  @override
  String get personaWeeklyMetricsSubtitle =>
      'Base local de 7 dias para alcance, relevância e lembretes';

  @override
  String get personaWeeklyMetricsCopyMarkdown => 'Copiar Markdown';

  @override
  String get personaWeeklyMetricsShareMarkdown => 'Compartilhar';

  @override
  String get personaWeeklyMetricsCopiedSnackbar =>
      'Resumo semanal em Markdown copiado.';

  @override
  String get personaWeeklyMetricsLoadError =>
      'Não foi possível carregar as métricas semanais das personas.';

  @override
  String get personaWeeklyMetricsPrivacyNote =>
      'Base 100% local. As exportações contêm apenas contagens agregadas — sem conteúdo de notas ou conversas.';

  @override
  String personaWeeklyMetricsPeriod(String start, String end, int days) {
    return 'Período: $start a $end ($days dias)';
  }

  @override
  String get personaWeeklyMetricsStatusInsufficient => 'Dados insuficientes';

  @override
  String get personaWeeklyMetricsStatusEstablishing => 'Estabelecendo base';

  @override
  String get personaWeeklyMetricsStatusEstablished => 'Base estabelecida';

  @override
  String get personaWeeklyMetricsBaselineNote =>
      'Coletando amostras locais para a base — ainda sem metas fixas.';

  @override
  String personaWeeklyMetricsSamplesSummary(int deliveries, int nudges,
      int greetings, int relevance, int reminders, int taps, int feedback) {
    return 'Amostras: $deliveries entregas ($nudges contextuais, $greetings saudações) · $relevance relevância · $reminders lembretes ($taps toques) · $feedback feedback';
  }

  @override
  String get personaWeeklyMetricsSectionDailyReach => '1. Alcance diário';

  @override
  String get personaWeeklyMetricsAndroidDeliveryDays =>
      'Dias com entrega no Android';

  @override
  String get personaWeeklyMetricsBackgroundDeliveryDays =>
      'Dias com entrega em segundo plano/tela bloqueada';

  @override
  String get personaWeeklyMetricsDaysWithContextualNudge =>
      'Dias com lembrete contextual';

  @override
  String get personaWeeklyMetricsDaysWithDailyGreeting =>
      'Dias com saudação diária';

  @override
  String get personaWeeklyMetricsSectionMeaningfulReturn =>
      '2. Taxa de retorno relevante';

  @override
  String get personaWeeklyMetricsExcludesOpenOnly =>
      'Exclui apenas abertura de notificação';

  @override
  String get personaWeeklyMetricsContextualNudge => 'Lembrete contextual';

  @override
  String get personaWeeklyMetricsDailyGreeting => 'Saudação diária';

  @override
  String get personaWeeklyMetricsOverall => 'Geral';

  @override
  String personaWeeklyMetricsOpensSummary(int opens, String rate) {
    return 'aberturas: $opens ($rate)';
  }

  @override
  String get personaWeeklyMetricsSectionContextRelevance =>
      '3. Relevância de contexto';

  @override
  String personaWeeklyMetricsContextRelevanceBreakdown(
      int rightTarget, int clearWhyNow, int total) {
    return 'alvo certo: $rightTarget/$total · motivo claro: $clearWhyNow/$total';
  }

  @override
  String get personaWeeklyMetricsNoRelevanceSamples =>
      'Ainda sem amostras de relevância. Avalie mensagens proativas das personas no chat.';

  @override
  String get personaWeeklyMetricsSectionReminderReliability =>
      '4. Confiabilidade de lembretes';

  @override
  String get personaWeeklyMetricsOnTime => 'Entrega no horário';

  @override
  String personaWeeklyMetricsReminderBreakdown(
      int late, int missed, int duplicate) {
    return 'Atrasados: $late · Perdidos: $missed · Duplicados: $duplicate';
  }

  @override
  String get personaWeeklyMetricsCorrectTargetOpen =>
      'Abertura no alvo correto';

  @override
  String get personaWeeklyMetricsSectionFeedbackAdaptation =>
      '5. Adaptação ao feedback';

  @override
  String get personaWeeklyMetricsOverallHonored => 'Respeitados no geral';

  @override
  String get personaWeeklyMetricsDirectiveSnooze => 'Adiamento';

  @override
  String get personaWeeklyMetricsDirectiveDismissal => 'Descarte';

  @override
  String get personaWeeklyMetricsDirectivePreferenceChange =>
      'Mudança de preferência';

  @override
  String get personaWeeklyMetricsNotAvailable => 'n/d';

  @override
  String get personaWeeklyMetricsRefreshError =>
      'Não foi possível atualizar as métricas — exibindo o último relatório carregado.';

  @override
  String get personaWeeklyMetricsCopyError =>
      'Não foi possível copiar o resumo em Markdown.';

  @override
  String get personaWeeklyMetricsShareError =>
      'Não foi possível compartilhar o resumo em Markdown.';

  @override
  String get personaRelevanceRelevant => 'Relevante';

  @override
  String get personaRelevanceOffTarget => 'Fora do alvo';

  @override
  String get personaRelevanceClearWhyNow => 'Motivo claro';

  @override
  String get personaRelevanceDismissTooltip =>
      'Ocultar avaliação de relevância';

  @override
  String get personaRelevanceSavedSnackbar =>
      'Avaliação de relevância salva localmente.';

  @override
  String get personaRelevanceSaveErrorSnackbar =>
      'Não foi possível salvar a avaliação de relevância. Tente novamente.';

  @override
  String get horizonteTodayNextTask => 'Próxima tarefa';

  @override
  String get horizonteTodayCaptureAction => 'Capturar';

  @override
  String get horizonteTodayLastLightExplore => 'Explorar luz do dia';

  @override
  String get horizonteActivityTitle => 'Atividade atual';

  @override
  String get horizonteActivityIdleTitle => 'Tudo calmo agora';

  @override
  String get horizonteActivityIdleSubtitle =>
      'Nenhuma atividade em andamento neste aparelho.';

  @override
  String get horizonteActivityPausedTitle => 'Processamento pausado';

  @override
  String get horizonteActivityPausedSubtitle =>
      'Seu conteúdo está salvo neste aparelho.';

  @override
  String get horizonteActivityResume => 'Retomar';

  @override
  String get horizonteActivityStop => 'Parar atividade';

  @override
  String get horizonteCaptureTitle => 'O que você quer guardar?';

  @override
  String get horizonteCaptureWriteNote => 'Escrever uma nota';

  @override
  String get horizonteCaptureRecordAudio => 'Gravar áudio';

  @override
  String get horizonteCaptureCreateTask => 'Criar tarefa';

  @override
  String get horizonteCaptureDraftPreserved => 'Rascunho preservado';

  @override
  String get horizonteCaptureDraftSubtitle => 'Volte para continuar';

  @override
  String get horizonteDrawerGroupLibrary => 'Biblioteca';

  @override
  String get horizonteDrawerGroupIntelligence => 'Inteligência';

  @override
  String get horizonteDrawerGroupAccount => 'Conta';

  @override
  String get horizonteShortcutsListTitle => 'Acesso rápido';

  @override
  String get horizonteShortcutsViewAsList => 'Ver como lista';

  @override
  String get horizonteSetupHeadline => 'Comece pelo diário';

  @override
  String get horizonteSetupLocalHint =>
      'Usar só neste celular · conectar o PC depois';

  @override
  String get horizonteLanguageApply => 'Aplicar idioma';

  @override
  String get horizonteLanguagePreviewLabel => 'Prévia';

  @override
  String get speechModelWifiWaiting =>
      'Aguardando Wi-Fi para evitar consumo de dados móveis. Desligue \"Baixar somente no Wi-Fi\" para baixar agora.';

  @override
  String get horizonteVoiceCaptureTitle => 'Gravar nota';

  @override
  String get horizonteVoiceReviewHint =>
      'Revise e edite a transcrição antes de enviar.';

  @override
  String get horizonteVoiceContinue => 'Continuar para revisão';

  @override
  String get horizonteVoiceTryAgain => 'Gravar novamente';

  @override
  String get horizonteVoiceInterruptedInBackground =>
      'A gravação foi interrompida em segundo plano. Grave novamente quando quiser.';

  @override
  String get globalSearchCardOnlyFiltersHint =>
      'Filtros de mídia e etiqueta exibem apenas registros do diário.';

  @override
  String get horizonteActivityPause => 'Pausar gravação';

  @override
  String horizonteActivityActiveCount(int count) {
    return '$count em andamento';
  }

  @override
  String horizonteActivityBatchProgress(int done, int total) {
    return '$done de $total concluídas';
  }

  @override
  String get journalingStatsTitle => 'Estatísticas do diário';

  @override
  String get journalingStatsRange7d => '7 dias';

  @override
  String get journalingStatsRange30d => '30 dias';

  @override
  String get journalingStatsRange90d => '90 dias';

  @override
  String get journalingStatsCurrentStreak => 'Sequência atual';

  @override
  String get journalingStatsActiveDays => 'Dias ativos';

  @override
  String get journalingStatsTotalEntries => 'Total de registros';

  @override
  String get journalingStatsTotalWords => 'Total de palavras';

  @override
  String journalingStatsDaysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias',
      one: '1 dia',
    );
    return '$_temp0';
  }

  @override
  String get journalingStatsFirstDayNote =>
      'Um começo tranquilo — seu primeiro dia neste período já está registrado.';

  @override
  String get journalingStatsEmptyMessage =>
      'Ainda não há registros neste período. Quando você escrever, seu ritmo aparecerá aqui com calma.';

  @override
  String get journalingStatsLoadError =>
      'Não foi possível carregar as estatísticas do diário agora.';

  @override
  String get journalingStatsRefreshError =>
      'Não foi possível atualizar as estatísticas do diário. Exibindo os dados carregados anteriormente.';

  @override
  String get journalingStatsActivitySection => 'Atividade';

  @override
  String get journalingStatsActivityDailySubtitle => 'Registros por dia';

  @override
  String get journalingStatsActivityWeeklySubtitle => 'Registros por semana';

  @override
  String journalingStatsActivityChartDailySemantics(String startDate,
      String endDate, int activeCount, int totalCount, int peakCount) {
    String _temp0 = intl.Intl.pluralLogic(
      peakCount,
      locale: localeName,
      other: 'registros',
      one: 'registro',
    );
    return 'Gráfico de atividade de $startDate a $endDate. $activeCount de $totalCount dias ativos, pico de $peakCount $_temp0 em um dia.';
  }

  @override
  String journalingStatsActivityChartWeeklySemantics(String startDate,
      String endDate, int activeCount, int totalCount, int peakCount) {
    String _temp0 = intl.Intl.pluralLogic(
      peakCount,
      locale: localeName,
      other: 'registros',
      one: 'registro',
    );
    return 'Gráfico de atividade de $startDate a $endDate. $activeCount de $totalCount semanas ativas, pico de $peakCount $_temp0 em uma semana.';
  }

  @override
  String get journalingStatsSourcesSection => 'Formatos de registro';

  @override
  String get journalingStatsSourceText => 'Texto';

  @override
  String get journalingStatsSourceImages => 'Fotos';

  @override
  String get journalingStatsSourceAudio => 'Áudio';

  @override
  String get journalingStatsTopTagsSection => 'Tags principais';

  @override
  String get journalingStatsNoTags =>
      'As tags usadas nos seus registros aparecerão aqui.';

  @override
  String calendarStatsStreakLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sequência de $count dias',
      one: 'Sequência de 1 dia',
    );
    return '$_temp0';
  }

  @override
  String calendarStatsActiveMonthLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dias ativos neste mês',
      one: '1 dia ativo neste mês',
    );
    return '$_temp0';
  }

  @override
  String get calendarStatsEmptySummary =>
      'Comece seu ritmo — ver estatísticas do diário';

  @override
  String get calendarStatsOpenTooltip => 'Abrir estatísticas do diário';

  @override
  String get calendarStatsLoading => 'Carregando estatísticas do diário...';

  @override
  String get calendarStatsLoadError =>
      'Não foi possível carregar as estatísticas';

  @override
  String get calendarMonthLoadError =>
      'Não foi possível carregar os registros deste mês.';

  @override
  String get journalMapTitle => 'Mapa';

  @override
  String get journalMapEmptyTitle => 'Nenhuma memória com localização ainda';

  @override
  String get journalMapEmptyDescription =>
      'Abra qualquer registro e adicione uma localização para ver suas memórias no mapa.';

  @override
  String get journalMapLoadError =>
      'Não foi possível carregar as localizações do mapa agora.';

  @override
  String journalMapEntriesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count registros',
      one: '1 registro',
    );
    return '$_temp0';
  }

  @override
  String journalMapPlacesSummary(int entryCount, int placeCount) {
    String _temp0 = intl.Intl.pluralLogic(
      entryCount,
      locale: localeName,
      other: '$entryCount memórias',
      one: '1 memória',
    );
    String _temp1 = intl.Intl.pluralLogic(
      placeCount,
      locale: localeName,
      other: '$placeCount lugares',
      one: '1 lugar',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get journalMapFitAllTooltip => 'Mostrar todos os marcadores';

  @override
  String get journalMapRefreshTooltip => 'Atualizar mapa';

  @override
  String get journalMapOfflineTilesNotice =>
      'Mapa sem conexão. Seus marcadores continuam funcionando.';

  @override
  String get journalMapUnknownPlace => 'Local marcado';

  @override
  String get journalMapUntitledEntry => 'Registro sem título';

  @override
  String journalMapPinSemanticLabel(String place, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count registros',
      one: '1 registro',
    );
    return '$place, $_temp0';
  }

  @override
  String get journalReminderTitle => 'Lembrete diário do diário';

  @override
  String get journalReminderDescription =>
      'Agende uma notificação local para abrir um novo registro';

  @override
  String get journalReminderEnableLabel => 'Lembrete diário';

  @override
  String get journalReminderEnableSubtitle =>
      'Enviar um lembrete local nos dias selecionados';

  @override
  String get journalReminderTimeLabel => 'Horário do lembrete';

  @override
  String get journalReminderDaysLabel => 'Repetir em';

  @override
  String get journalReminderCustomPromptLabel =>
      'Pergunta personalizada (opcional)';

  @override
  String get journalReminderCustomPromptHint => 'ex.: O que marcou o seu dia?';

  @override
  String get journalReminderChannelName => 'Lembretes diários do diário';

  @override
  String get journalReminderChannelDescription =>
      'Lembretes locais agendados para escrever no diário';

  @override
  String get journalReminderDefaultNotificationTitle =>
      'Hora de escrever no diário';

  @override
  String get journalReminderDefaultNotificationBody =>
      'Reserve um minuto para registrar um pensamento ou memória.';

  @override
  String get journalReminderPermissionBlockedTitle =>
      'As notificações estão desativadas';

  @override
  String get journalReminderPermissionBlockedBody =>
      'Permita notificações para receber seu lembrete diário do diário.';

  @override
  String get journalReminderRequestPermission => 'Permitir notificações';

  @override
  String get journalReminderOpenSystemSettings => 'Configurações do sistema';

  @override
  String get journalReminderWeekdayMon => 'Seg';

  @override
  String get journalReminderWeekdayTue => 'Ter';

  @override
  String get journalReminderWeekdayWed => 'Qua';

  @override
  String get journalReminderWeekdayThu => 'Qui';

  @override
  String get journalReminderWeekdayFri => 'Sex';

  @override
  String get journalReminderWeekdaySat => 'Sáb';

  @override
  String get journalReminderWeekdaySun => 'Dom';

  @override
  String get journalReminderScheduleSaved => 'Lembrete diário atualizado.';

  @override
  String get journalReminderScheduleError =>
      'Não foi possível atualizar o agendamento do lembrete.';

  @override
  String get journalReminderLoadError =>
      'Não foi possível carregar as configurações de lembrete.';

  @override
  String get journalReminderMinOneDaySelected =>
      'Selecione pelo menos um dia ou desative o lembrete diário acima.';

  @override
  String get loadingStoredBackups => 'Carregando backups salvos...';

  @override
  String get storedBackupsLoadError =>
      'Não foi possível carregar os backups salvos.';

  @override
  String get estimatedSizeLoadError =>
      'Não foi possível calcular o tamanho do backup.';

  @override
  String get backupLocationLoadError =>
      'Não foi possível ler o local do backup.';

  @override
  String get writingTemplatesTitle => 'Modelos de escrita';

  @override
  String get writingTemplatesDescription =>
      'Crie e gerencie modelos reutilizáveis para captura rápida.';

  @override
  String get writingTemplatesManage => 'Gerenciar';

  @override
  String get writingTemplatesNew => 'Novo modelo';

  @override
  String get writingTemplatesEdit => 'Editar modelo';

  @override
  String get writingTemplatesDelete => 'Excluir modelo';

  @override
  String get writingTemplatesBuiltInSection => 'Modelos integrados';

  @override
  String get writingTemplatesCustomSection => 'Seus modelos';

  @override
  String get writingTemplatesBuiltInBadge => 'Integrado';

  @override
  String get writingTemplatesEmptyCustom =>
      'Nenhum modelo personalizado ainda. Crie um para reutilizar sua estrutura.';

  @override
  String get writingTemplateTitleLabel => 'Nome do modelo';

  @override
  String get writingTemplateTitleHint => 'Ex.: Notas de 1:1 ou Revisão do dia';

  @override
  String get writingTemplateBodyLabel => 'Conteúdo do modelo (Markdown)';

  @override
  String get writingTemplateBodyHint =>
      '## Destaques\n- \n\n## Próximos passos\n- ';

  @override
  String get writingTemplateValidationEmpty =>
      'Preencha o nome e o conteúdo do modelo.';

  @override
  String get writingTemplateDeleteConfirmTitle => 'Excluir modelo?';

  @override
  String get writingTemplateDeleteConfirmMessage =>
      'Este modelo personalizado será removido permanentemente.';

  @override
  String get writingTemplateDiscardConfirmTitle => 'Descartar alterações?';

  @override
  String get writingTemplateDiscardConfirmMessage =>
      'Você tem alterações não salvas neste modelo. Deseja descartá-las?';

  @override
  String get writingTemplateApplyTitle => 'Aplicar modelo?';

  @override
  String get writingTemplateApplyMessage =>
      'Você já tem texto nesta nota. Deseja anexar o modelo abaixo do rascunho ou substituí-lo?';

  @override
  String get writingTemplateAppend => 'Anexar';

  @override
  String get writingTemplateReplace => 'Substituir';

  @override
  String get writingTemplateMorningCheckInTitle => 'Check-in matinal';

  @override
  String get writingTemplateDailyGratitudeTitle => 'Gratidão diária';

  @override
  String get writingTemplateWeeklyReviewTitle => 'Revisão semanal';

  @override
  String get writingTemplateMeetingNotesTitle => 'Notas de reunião';

  @override
  String get lumenNotesTitle => 'Notas do Lumen';

  @override
  String get lumenNoteTitle => 'Nota do Lumen';

  @override
  String get lumenNotesLoadFailed => 'Não foi possível carregar as notas.';

  @override
  String get lumenNotesEmpty => 'Nenhuma nota do Lumen sincronizada ainda.';

  @override
  String get lumenNoteUntitled => 'Sem título';

  @override
  String get lumenNoteSummarySection => 'Resumo';

  @override
  String get lumenNoteKeyPointsSection => 'Pontos-chave';

  @override
  String get lumenNoteActionsSection => 'Ações (só leitura)';

  @override
  String get lumenNoteTranscriptSection => 'Transcrição';

  @override
  String get lumenNoteCommentsSection => 'Comentários';

  @override
  String get lumenNoteNoComments => 'Nenhum comentário ainda.';

  @override
  String lumenNoteReplyingTo(String name) {
    return 'Respondendo a $name';
  }

  @override
  String get lumenNoteCancelReply => 'Cancelar resposta';

  @override
  String get lumenNoteReplyHint => 'Escreva uma resposta...';

  @override
  String get lumenNoteSendReply => 'Enviar resposta';

  @override
  String get lumenNoteAuthorYou => 'Você';

  @override
  String get lumenNoteAuthorPersona => 'Persona';

  @override
  String get lumenNoteReplyAction => 'Responder';

  @override
  String get lumenNoteReplyFailed =>
      'Não foi possível enviar a resposta. Tente novamente.';

  @override
  String get lumenNoteDeleteFailed =>
      'Não foi possível apagar o comentário. Tente novamente.';

  @override
  String get lumenNotesLoading => 'Carregando notas do Lumen';

  @override
  String get lumenNotesSyncFailed =>
      'Não foi possível sincronizar com o Lumen. Mostrando as notas salvas neste celular.';

  @override
  String get lumenNoteTodoDone => 'Concluída';

  @override
  String get lumenNoteTodoOpen => 'Pendente';

  @override
  String get lumenNoteDeleteConfirmTitle => 'Apagar comentário?';

  @override
  String get lumenNoteDeleteConfirmBody =>
      'Este comentário será removido da nota.';

  @override
  String get lumenNoteDeleteAction => 'Apagar';

  @override
  String get lumenNoteDeleteComment => 'Apagar comentário';

  @override
  String get lumenNotesSearchHint => 'Buscar nas notas do Lumen...';

  @override
  String get lumenNotesSearchClear => 'Limpar busca';

  @override
  String get lumenNotesFilterAll => 'Todos';

  @override
  String get lumenNotesSearchEmpty =>
      'Nenhuma nota do Lumen corresponde à busca.';

  @override
  String get lumenNotesClearFilters => 'Limpar filtros';

  @override
  String get lumenNoteCopyMarkdown => 'Copiar nota';

  @override
  String get lumenNoteCopied => 'Nota copiada para a área de transferência.';

  @override
  String get lumenNoteCopyFailed => 'Não foi possível copiar a nota.';

  @override
  String get lumenNoteShareMarkdown => 'Compartilhar nota';

  @override
  String get lumenNoteShareFailed => 'Não foi possível compartilhar a nota.';

  @override
  String get lumenNoteCommentsLoading => 'Carregando comentários...';

  @override
  String get lumenNoteCommentsLoadFailed =>
      'Não foi possível carregar os comentários.';

  @override
  String get lumenNoteDiscardReplyTitle => 'Descartar resposta?';

  @override
  String get lumenNoteDiscardReplyBody =>
      'Sua resposta não enviada será perdida.';

  @override
  String get lumenNoteDiscardReplyAction => 'Descartar';

  @override
  String get lumenNoteKeepEditing => 'Continuar editando';

  @override
  String get todoShortcutsLumenUniqueTimesWarning =>
      'Os atalhos só sincronizam com o Lumen com 3 horários diferentes';

  @override
  String chatReplyingTo(String name) {
    return 'Em resposta a $name';
  }

  @override
  String chatReplyingToSemantics(String speaker, String target) {
    return '$speaker em resposta a $target';
  }

  @override
  String get discussionInProgress => 'Personas conversando…';

  @override
  String get discussionStop => 'Parar';

  @override
  String get discussionStopSemantics => 'Parar conversa entre personas';

  @override
  String get discussionHearAnotherView => 'Ouvir outro ponto de vista';

  @override
  String get personaDiscussionSettingTitle => 'Debate entre personas';

  @override
  String get personaDiscussionTokensNote => 'Falas extras usam mais tokens.';

  @override
  String get personaDiscussionOptionSingle => 'Uma chamada por mensagem';

  @override
  String personaDiscussionOptionExtra(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'falas extras',
      one: 'fala extra',
    );
    return 'Até $count $_temp0';
  }

  @override
  String get personaVoicePilotTitle => 'Piloto de vozes das personas';

  @override
  String get personaVoicePilotDescription =>
      'Aplica o tom direto nas 5 personas piloto. Você pode reverter a qualquer momento.';

  @override
  String get conversationsTitle => 'Conversas';

  @override
  String get conversationsSearch => 'Buscar conversa';

  @override
  String get conversationsNoMatch => 'Nenhuma conversa com esse texto.';

  @override
  String get conversationsNew => 'Nova conversa';

  @override
  String get conversationsReadOnly => 'somente leitura';

  @override
  String get conversationDeleted => 'Conversa apagada';

  @override
  String get moreActions => 'Mais ações';

  @override
  String get undoAction => 'Desfazer';

  @override
  String get conversationsLoadFailed =>
      'Não foi possível abrir suas conversas agora.';

  @override
  String get chatEmptyTitle => 'Sobre o que você quer pensar?';

  @override
  String get chatEmptyBody => 'Posso ler o diário, as tarefas e a memória.';

  @override
  String get chatStarterOverdue => 'Quais tarefas atrasadas resolvo primeiro?';

  @override
  String get chatStarterPlanToday =>
      'Me ajude a planejar hoje com as tarefas abertas';

  @override
  String get chatStarterToday => 'O que se destaca no que registrei hoje?';

  @override
  String get chatStarterWeek => 'O que meus registros mostraram nesta semana?';

  @override
  String get technicalDetails => 'Detalhes técnicos';

  @override
  String get chatInputHint => 'Pergunte ou conte algo';

  @override
  String get insightsTitle => 'Insights';

  @override
  String insightBasedOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count registros',
      one: '1 registro',
    );
    return 'Baseado em $_temp0';
  }

  @override
  String get insightWhereFrom => 'De onde veio';

  @override
  String get insightUnpin => 'Desafixar';

  @override
  String get insightPin => 'Fixar';

  @override
  String get insightNotHelpful => 'Não ajuda';

  @override
  String get insightDiscuss => 'Conversar sobre isto';

  @override
  String get insightUntitledRecord => 'Registro sem título';

  @override
  String get horizonteDrawerGroupGoTo => 'Ir para';

  @override
  String get personasMenu => 'Personas';

  @override
  String get personaJoinsConversations => 'Participa das conversas';

  @override
  String get personaEdit => 'Editar persona';

  @override
  String get personaDelete => 'Excluir persona';

  @override
  String get personaChoose => 'Escolher uma persona';

  @override
  String get personasEmptyBody =>
      'Personas leem seus registros por ângulos diferentes e conversam com você.';

  @override
  String get calendarKindRecord => 'Registro';

  @override
  String get calendarKindTask => 'Tarefa';

  @override
  String get calendarKindTaskDone => 'Feita';

  @override
  String calendarDayRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count registros',
      one: '1 registro',
    );
    return '$_temp0';
  }

  @override
  String calendarDayOpenTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tarefas abertas',
      one: '1 tarefa aberta',
    );
    return '$_temp0';
  }

  @override
  String get calendarLegend =>
      'O sol cresce com os registros do dia; um ponto marca tarefa aberta.';

  @override
  String calendarNothingOnDate(Object date) {
    return 'Nada em $date';
  }

  @override
  String get calendarTasksLoadError =>
      'Não foi possível carregar suas tarefas.';

  @override
  String get agendaTitle => 'Agenda';

  @override
  String get settingsGroupModel => 'Inteligência artificial';

  @override
  String get settingsGroupPersonas => 'Personas e comentários';

  @override
  String get settingsGroupJournal => 'Diário';

  @override
  String get settingsGroupTasks => 'Tarefas e assistente';

  @override
  String get settingsGroupVoice => 'Voz e transcrição';

  @override
  String get settingsGroupPrivacy => 'Busca, privacidade e permissões';

  @override
  String get settingsGroupData => 'Dados e backup';

  @override
  String get settingsGroupLumen => 'Lumen no computador';

  @override
  String get settingsGroupGeneral => 'Idioma e aplicativo';

  @override
  String get settingsGroupAdvanced => 'Avançado';

  @override
  String get settingsAdvancedSummary => 'Laboratório, diagnósticos e consumo';

  @override
  String get settingsStateNoModel => 'Nenhum modelo configurado';

  @override
  String settingsStatePersonas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas participam das conversas',
      one: '1 persona participa das conversas',
      zero: 'Nenhuma persona participa das conversas',
    );
    return '$_temp0';
  }

  @override
  String settingsStateReminderOn(Object time) {
    return 'Lembrete às $time';
  }

  @override
  String get settingsStateReminderOff => 'Lembrete desligado';

  @override
  String get settingsStateTranscriptionLocal => 'Transcreve neste aparelho';

  @override
  String get settingsStateTranscriptionCloud =>
      'Transcreve com o serviço configurado';

  @override
  String get settingsStateSearchMeaning => 'Busca por significado ligada';

  @override
  String get settingsStateSearchWords => 'Busca por palavras';

  @override
  String get settingsStatePermissionMissing => 'Falta uma permissão';

  @override
  String settingsStateBackupLast(Object date) {
    return 'Último backup automático em $date';
  }

  @override
  String get settingsStateBackupPending =>
      'Backup automático ligado, nenhum feito ainda';

  @override
  String get settingsStateBackupOff => 'Backup automático desligado';

  @override
  String get settingsStateLumenPaired => 'Pareado';

  @override
  String get settingsStateLumenNotPaired => 'Não pareado';

  @override
  String get settingsChangePhoto => 'Trocar foto';

  @override
  String get settingsDebugSummary =>
      'Registros técnicos, tarefas, agentes e consumo de modelos';

  @override
  String get systemAuthorizationSubtitle =>
      'Notificações, microfone, fotos e saúde';

  @override
  String get memoryRecentSection => 'Aprendido há pouco';

  @override
  String memoryOriginRecord(Object date) {
    return 'Do registro de $date';
  }

  @override
  String get memoryOriginRecordNoDate => 'De um registro';

  @override
  String memoryOriginConversation(Object date) {
    return 'De uma conversa em $date';
  }

  @override
  String memoryOriginLearned(Object date) {
    return 'Aprendido em $date';
  }

  @override
  String get memoryOriginProfile => 'Resumo de vários registros';

  @override
  String get memoryDeclared => 'Corrigido por você';

  @override
  String get memorySeeSource => 'Ver origem';

  @override
  String get memoryCorrect => 'Corrigir';

  @override
  String get memoryForget => 'Esquecer';

  @override
  String get memoryForgotten => 'Lembrança esquecida';

  @override
  String get memoryChangeFailed =>
      'Não foi possível mudar a lembrança. Tente de novo.';

  @override
  String get memoryUpdateTitle => 'Seu perfil foi reescrito';

  @override
  String memoryUpdateSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count linhas mudaram. Veja e escolha.',
      one: '1 linha mudou. Veja e escolha.',
    );
    return '$_temp0';
  }

  @override
  String get memoryUpdateBefore => 'Antes';

  @override
  String get memoryUpdateAfter => 'Agora';

  @override
  String get memoryUpdateBecause => 'Porque você registrou';

  @override
  String get memoryUpdateKeepNew => 'Ficar com o novo';

  @override
  String get memoryUpdateKeepOld => 'Voltar ao anterior';

  @override
  String get memoryEmptyBody =>
      'Nada lembrado ainda. O que for duradouro nos seus registros aparece aqui.';

  @override
  String knowledgeChangedOn(Object date) {
    return 'Mudou em $date';
  }

  @override
  String get knowledgeSeeRecord => 'Ver o registro mais recente dele';

  @override
  String get knowledgeFolders => 'Pastas';

  @override
  String todayTasksSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Faltam $count tarefas hoje.',
      one: 'Falta 1 tarefa hoje.',
      zero: 'Nada marcado para hoje.',
    );
    return '$_temp0';
  }

  @override
  String todayEntriesSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count registros guardados.',
      one: '1 registro guardado.',
      zero: 'Nenhum registro ainda.',
    );
    return '$_temp0';
  }

  @override
  String todayOverdue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count atrasadas',
      one: '1 atrasada',
    );
    return '$_temp0';
  }

  @override
  String todayAfterTime(Object time) {
    return 'A seguir, depois das $time';
  }

  @override
  String get todayNothingAfter => 'Nada marcado';

  @override
  String get todayRestIsYours => 'O resto do dia é seu.';

  @override
  String get todayBackToNow => 'Voltar para agora';

  @override
  String get todayHappened => 'O que aconteceu';

  @override
  String get todayTalk => 'Conversar com a Segunda Mente';

  @override
  String get todayTalkHint => 'Pergunte sobre o seu dia ou seus registros';

  @override
  String get focusStart => 'Focar nesta tarefa';

  @override
  String get focusTitle => 'Foco';

  @override
  String get focusPause => 'Pausar';

  @override
  String get focusResume => 'Retomar';

  @override
  String get focusExit => 'Sair do foco';

  @override
  String get focusDone => 'Concluir tarefa';

  @override
  String get focusOver => 'O tempo acabou. Conclua ou continue.';

  @override
  String get focusMore => 'Mais 5 minutos';

  @override
  String focusRemaining(Object time) {
    return 'Faltam $time';
  }

  @override
  String focusPresetMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String focusPresetTooltip(int minutes) {
    return 'Definir duração do foco para $minutes minutos';
  }

  @override
  String get focusSubtractFive => '-5 min';

  @override
  String get focusAddFive => '+5 min';

  @override
  String get focusSubtractFiveTooltip => 'Diminuir 5 minutos';

  @override
  String get focusAddFiveTooltip => 'Adicionar 5 minutos';

  @override
  String get inboxFilterAll => 'Todos';

  @override
  String get inboxEmptyAll => 'Nada esperando por você.';

  @override
  String inboxWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens esperando por você.',
      one: '1 item esperando por você.',
      zero: 'Nada esperando por você.',
    );
    return '$_temp0';
  }

  @override
  String get inboxOriginQuestion => 'Uma pergunta da IA';

  @override
  String get inboxOriginProposal => 'A IA sugere, você decide';

  @override
  String get inboxOriginComment => 'Novidade em um registro seu';

  @override
  String inboxOverdueTask(Object date) {
    return 'Tarefa atrasada · $date';
  }

  @override
  String get inboxPhotoOrAction => 'Mandou algo novo';

  @override
  String get captureTalk => 'Conversar com a Segunda Mente';

  @override
  String get entryEditTime => 'Mudar data e hora';

  @override
  String get entryEditPlace => 'Mudar local';

  @override
  String get entryConversation => 'Conversa';

  @override
  String get entryPhoto => 'Foto do registro';
}
