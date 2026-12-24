# Atlas de implementação

Riscos são hipóteses de uso. Os símbolos e linhas são evidência estática, não defeitos comprovados. Cada fluxo mostra uma decisão de design e uma variante de recuperação. IDs começam pela fatia.

## F01 · Hoje

### 01-01 · Hoje

Nova superfície proposta

**Hoje → Hoje.** Risco de perder urgências no histórico. Dar destaque a “Terça, 12 de maio”, mostrar “09:30   Revisar pauta” e “Lia deixou uma sugestão” antes de “Capturar”. Em “Rascunho preservado”, oferecer “Retomar” sem repetir a operação.

[Principal](imagens/01-01.png) · [Alternativa](imagens/01-01-b.png)

### 01-02 · Atividade atual

Nova superfície proposta

**Hoje → Atividade atual.** Risco de progresso fictício. Dar destaque a “Transcrevendo áudio”, mostrar “Celular • Início às 09:40” e “Áudio salvo no diário” antes de “Parar transcrição”. Em “Processamento pausado”, oferecer “Retomar” sem repetir a operação.

[Principal](imagens/01-02.png) · [Alternativa](imagens/01-02-b.png)

### 01-03 · Capturar

[lib/ui/main_screen/widgets/action_center_sheet.dart](../../lib/ui/main_screen/widgets/action_center_sheet.dart) · 13 ActionCenterSheet, 35 initState, 57 dispose, 148 dismissedCount, 227 actionCenterTitle

**Hoje → Capturar.** Risco de escolha de motor antes da intenção. Dar destaque a “O que você quer guardar?”, mostrar “Escrever uma nota” e “Gravar áudio” antes de “Criar tarefa”. Em “Rascunho preservado”, oferecer “Retomar” sem repetir a operação.

[Principal](imagens/01-03.png) · [Alternativa](imagens/01-03-b.png)

### 01-04 · Nota rápida

[lib/ui/floating_chat/widgets/floating_capture_screen.dart](../../lib/ui/floating_chat/widgets/floating_capture_screen.dart) · 16 FloatingCaptureScreen, 39 initState, 48 dispose, 71 floatingCapturePhotoTitle, 72 floatingCapturePasteTitle

**Hoje → Nota rápida.** Risco de perder rascunho ao sair. Dar destaque a “Ideia para o encontro”, mostrar “Anexar uma foto” e “Salvar no diário” antes de “Guardar nota”. Em “Rascunho preservado”, oferecer “Retomar” sem repetir a operação.

[Principal](imagens/01-04.png) · [Alternativa](imagens/01-04-b.png)

### 01-05 · Busca

[lib/ui/search/widgets/global_search_screen.dart](../../lib/ui/search/widgets/global_search_screen.dart) · 13 GlobalSearchScreen, 22 Function, 23 Function, 35 initState, 41 dispose

**Hoje → Busca.** Risco de misturar tipos de resultado. Dar destaque a “Reunião”, mostrar “3 registros no diário” e “2 tarefas em andamento” antes de “Filtrar resultados”. Em “Opção indisponível”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/01-05.png) · [Alternativa](imagens/01-05-b.png)

### 01-06 · Idioma

[lib/ui/core/widgets/language_picker.dart](../../lib/ui/core/widgets/language_picker.dart) · 5 showLanguagePickerSheet, 24 LanguageValueButton, 169 LanguagePickerSheet

**Hoje → Idioma.** Risco de troca sem prévia. Dar destaque a “Idioma do aplicativo”, mostrar “Português” e “English” antes de “Aplicar idioma”. Em “Opção indisponível”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/01-06.png) · [Alternativa](imagens/01-06-b.png)

### 01-07 · Desbloquear

[lib/ui/app_lock/widgets/lock_screen_page.dart](../../lib/ui/app_lock/widgets/lock_screen_page.dart) · 12 LockScreen, 16 Function, 35 initState, 44 dispose, 60 useFingerprintToUnlock

**Hoje → Desbloquear.** Risco de prévia privada visível. Dar destaque a “Seu diário está protegido”, mostrar “Biometria disponível” e “Usar código do aparelho” antes de “Desbloquear”. Em “Opção indisponível”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/01-07.png) · [Alternativa](imagens/01-07-b.png)

### 01-08 · Biblioteca

[lib/ui/main_screen/widgets/main_menu_drawer.dart](../../lib/ui/main_screen/widgets/main_menu_drawer.dart) · 8 MainMenuDrawer, 68 navTimeline, 74 navKnowledge, 80 todoTitle, 85 navChat

**Hoje → Biblioteca.** Risco de 14 destinos concorrentes. Dar destaque a “Diário e mídia”, mostrar “Conhecimento e temas” e “Memória e revisões” antes de “Abrir ajustes”. Em “Opção indisponível”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/01-08.png) · [Alternativa](imagens/01-08-b.png)

### 01-09 · Início

[lib/main.dart](../../lib/main.dart) · 72 dart, 144 handleNotificationResponseForTesting, 149 main, 278 RootShell, 287 Function

**Hoje → Início.** Risco de voltar à aba errada. Dar destaque a “Retomar de onde parei”, mostrar “Hoje • 3 tarefas” e “Última nota • Parque” antes de “Continuar”. Em “Opção indisponível”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/01-09.png) · [Alternativa](imagens/01-09-b.png)

### 01-10 · Atalhos

[lib/ui/main_screen/widgets/radial_menu.dart](../../lib/ui/main_screen/widgets/radial_menu.dart) · 9 RadialMenu, 33 RadialMenuState, 45 recalculating, 52 initState, 81 didChangeDependencies

**Hoje → Atalhos.** Risco de gesto difícil de descobrir. Dar destaque a “Acesso rápido”, mostrar “Nota por voz” e “Perguntar ao Lumen” antes de “Ver como lista”. Em “Opção indisponível”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/01-10.png) · [Alternativa](imagens/01-10-b.png)

### 01-11 · Voz offline

[lib/ui/main_screen/widgets/speech_model_download_sheet.dart](../../lib/ui/main_screen/widgets/speech_model_download_sheet.dart) · 13 Function, 26 speechModelDownloadNetworkError, 29 speechModelDownloadCorruptError, 31 speechModelDownloadGenericError, 36 showSpeechModelDownloadSheet

**Hoje → Voz offline.** Risco de consumo inesperado. Dar destaque a “Português do Brasil”, mostrar “Modelo local • 82 MB” e “Baixar apenas no Wi-Fi” antes de “Baixar modelo”. Em “Opção indisponível”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/01-11.png) · [Alternativa](imagens/01-11-b.png)

### 01-12 · Boas-vindas

[lib/ui/user_setup/widgets/user_setup_screen.dart](../../lib/ui/user_setup/widgets/user_setup_screen.dart) · 30 UserSetupScreen, 32 Function, 33 Function, 34 Function, 35 Function

**Hoje → Boas-vindas.** Risco de cadastro obrigatório. Dar destaque a “Comece pelo diário”, mostrar “Usar só neste celular” e “Conectar o PC depois” antes de “Continuar”. Em “Opção indisponível”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/01-12.png) · [Alternativa](imagens/01-12-b.png)

## F02 · Tarefas

### 02-01 · Tarefa concluída

Nova superfície proposta

**Tarefas → Tarefa concluída.** Risco de perder próxima ocorrência. Dar destaque a “Pauta revisada”, mostrar “Concluída agora” e “Próxima • Amanhã às 9h” antes de “Desfazer conclusão”. Em “Série alterada”, oferecer “Revisar série” sem repetir a operação.

[Principal](imagens/02-01.png) · [Alternativa](imagens/02-01-b.png)

### 02-02 · Planejar o dia

Nova superfície proposta

**Tarefas → Planejar o dia.** Risco de mudar vencimento ao planejar. Dar destaque a “2 escolhidas para hoje”, mostrar “Revisar pauta” e “Atrasada • Conferir ata” antes de “Incluir no meu dia”. Em “Dados incompletos”, oferecer “Revisar tarefa” sem repetir a operação.

[Principal](imagens/02-02.png) · [Alternativa](imagens/02-02-b.png)

### 02-03 · Repetição

Nova superfície proposta

**Tarefas → Repetição.** Risco de mudar toda a série. Dar destaque a “Toda terça-feira”, mostrar “Próxima • 19 mai” e “Alarme • 10 min antes” antes de “Salvar repetição”. Em “Série alterada”, oferecer “Revisar série” sem repetir a operação.

[Principal](imagens/02-03.png) · [Alternativa](imagens/02-03-b.png)

### 02-04 · Agenda

[lib/ui/calendar/widgets/calendar_screen.dart](../../lib/ui/calendar/widgets/calendar_screen.dart) · 16 CalendarScreen, 40 initState, 48 dispose, 152 calendar, 174 today

**Tarefas → Agenda.** Risco de confundir tarefa com evento. Dar destaque a “12 mai    Terça-feira”, mostrar “09:30   Revisar pauta” e “14:00   Reservar sala” antes de “Ver semana”. Em “Sem tarefas neste filtro”, oferecer “Limpar filtros” sem repetir a operação.

[Principal](imagens/02-04.png) · [Alternativa](imagens/02-04-b.png)

### 02-05 · Adicionar rápido

[lib/ui/floating_chat/widgets/floating_todo_add_screen.dart](../../lib/ui/floating_chat/widgets/floating_todo_add_screen.dart) · 11 FloatingTodoAddScreen, 27 initState

**Tarefas → Adicionar rápido.** Risco de campos demais na captura. Dar destaque a “Comprar café”, mostrar “Sem prazo” e “Escolher lista” antes de “Adicionar”. Em “Dados incompletos”, oferecer “Revisar tarefa” sem repetir a operação.

[Principal](imagens/02-05.png) · [Alternativa](imagens/02-05-b.png)

### 02-06 · Concluir tarefa

[lib/ui/floating_chat/widgets/floating_todo_complete_screen.dart](../../lib/ui/floating_chat/widgets/floating_todo_complete_screen.dart) · 8 FloatingTodoCompleteScreen, 26 initState

**Tarefas → Concluir tarefa.** Risco de encerrar série por engano. Dar destaque a “Preparar o café”, mostrar “Hoje • 08:00” e “Só esta ocorrência” antes de “Concluir”. Em “Dados incompletos”, oferecer “Revisar tarefa” sem repetir a operação.

[Principal](imagens/02-06.png) · [Alternativa](imagens/02-06-b.png)

### 02-07 · Editar tarefa

[lib/ui/todo/widgets/todo_editor_page.dart](../../lib/ui/todo/widgets/todo_editor_page.dart) · 40 showTodoEditorDialog, 48 Function, 49 Function, 159 Function, 160 Function

**Tarefas → Editar tarefa.** Risco de confusão entre alarme e prazo. Dar destaque a “Revisar pauta”, mostrar “Prazo • Hoje às 09:30” e “Lembrete • 10 min antes” antes de “Salvar tarefa”. Em “Dados incompletos”, oferecer “Revisar tarefa” sem repetir a operação.

[Principal](imagens/02-07.png) · [Alternativa](imagens/02-07-b.png)

### 02-08 · Criar tarefa

[lib/ui/todo/widgets/todo_quick_capture_sheet.dart](../../lib/ui/todo/widgets/todo_quick_capture_sheet.dart) · 12 TodoQuickCaptureResult, 24 TodoQuickCaptureSaved, 32 TodoQuickCaptureMoreOptions, 45 showTodoQuickCaptureSheet, 76 dispose

**Tarefas → Criar tarefa.** Risco de data interpretada sem revisão. Dar destaque a “Ligar amanhã às 10h”, mostrar “Data sugerida • 13 mai” e “Remover sugestão” antes de “Criar tarefa”. Em “Dados incompletos”, oferecer “Revisar tarefa” sem repetir a operação.

[Principal](imagens/02-08.png) · [Alternativa](imagens/02-08-b.png)

### 02-09 · Buscar tarefas

[lib/ui/todo/widgets/todo_search_screen.dart](../../lib/ui/todo/widgets/todo_search_screen.dart) · 10 TodoSearchScreen, 21 Function, 22 Function, 23 Function, 24 Function

**Tarefas → Buscar tarefas.** Risco de confundir concluídas com abertas. Dar destaque a “Pauta”, mostrar “Hoje • Revisar pauta” e “Concluída • Enviar pauta” antes de “Mostrar filtros”. Em “Sem tarefas neste filtro”, oferecer “Limpar filtros” sem repetir a operação.

[Principal](imagens/02-09.png) · [Alternativa](imagens/02-09-b.png)

### 02-10 · Atalhos de tarefas

[lib/ui/todo/widgets/todo_shortcut_settings_page.dart](../../lib/ui/todo/widgets/todo_shortcut_settings_page.dart) · 8 TodoShortcutSettingsPage, 23 initState, 34 todoShortcutsTitle, 46 todoShortcutsLoadFailed, 52 todoShortcutsDaysTitle

**Tarefas → Atalhos de tarefas.** Risco de ação acidental na tela bloqueada. Dar destaque a “Na tela inicial”, mostrar “Adicionar em um toque” e “Pedir desbloqueio” antes de “Aplicar atalhos”. Em “Dados incompletos”, oferecer “Revisar tarefa” sem repetir a operação.

[Principal](imagens/02-10.png) · [Alternativa](imagens/02-10-b.png)

### 02-11 · Tarefas

[lib/ui/todo/widgets/todo_screen.dart](../../lib/ui/todo/widgets/todo_screen.dart) · 37 TodoScreen, 57 initState, 81 didUpdateWidget, 95 dispose, 144 activeAssistantMissingItem

**Tarefas → Tarefas.** Risco de atrasos escondidos por filtros. Dar destaque a “Hoje   3     Próximas   5”, mostrar “Revisar pauta • 09:30” e “Reservar sala • 14:00” antes de “Nova tarefa”. Em “Sem tarefas neste filtro”, oferecer “Limpar filtros” sem repetir a operação.

[Principal](imagens/02-11.png) · [Alternativa](imagens/02-11-b.png)

## F03 · Diário

### 03-01 · Revisar nota

Nova superfície proposta

**Diário → Revisar nota.** Risco de transcrição incorreta. Dar destaque a “Ideia para o encontro”, mostrar “Texto transcrito • Editar” e “Áudio • 14 segundos” antes de “Salvar no diário”. Em “Processamento pausado”, oferecer “Retomar” sem repetir a operação.

[Principal](imagens/03-01.png) · [Alternativa](imagens/03-01-b.png)

### 03-02 · Gravar nota

Nova superfície proposta

**Diário → Gravar nota.** Risco de salvar gravação sem revisão. Dar destaque a “00:14   Gravando”, mostrar “Microfone em uso” e “Pausar gravação” antes de “Encerrar e revisar”. Em “Processamento pausado”, oferecer “Retomar” sem repetir a operação.

[Principal](imagens/03-02.png) · [Alternativa](imagens/03-02-b.png)

### 03-03 · Correções

[lib/ui/corrections/widgets/corrections_screen.dart](../../lib/ui/corrections/widgets/corrections_screen.dart) · 10 CorrectionsScreen, 21 initState, 32 correctionsSaved, 47 correctionsTitle, 59 correctionsEmpty

**Diário → Correções.** Risco de alterar original sem perceber. Dar destaque a “Trecho reconhecido”, mostrar “Ouviu • pasta” e “Correção • pauta” antes de “Confirmar correção”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-03.png) · [Alternativa](imagens/03-03-b.png)

### 03-04 · Glossário

[lib/ui/glossary/widgets/glossary_screen.dart](../../lib/ui/glossary/widgets/glossary_screen.dart) · 12 GlossaryScreen, 25 initState, 31 dispose, 43 glossaryRejected, 58 glossaryTitle

**Diário → Glossário.** Risco de alteração sem noção de impacto. Dar destaque a “Termos pessoais”, mostrar “Ata • resumo da reunião” e “Usado em 3 registros” antes de “Editar termo”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-04.png) · [Alternativa](imagens/03-04-b.png)

### 03-05 · Conhecimento

[lib/ui/knowledge/widgets/knowledge_base_screen.dart](../../lib/ui/knowledge/widgets/knowledge_base_screen.dart) · 16 KnowledgeBaseScreen, 30 KnowledgeBaseScreenState, 34 dispose, 40 scrollToTopAndRefresh, 64 navMenu

**Diário → Conhecimento.** Risco de árvore profunda. Dar destaque a “Recentes”, mostrar “Guia de reuniões” e “Pasta • Referências” antes de “Buscar arquivos”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-05.png) · [Alternativa](imagens/03-05-b.png)

### 03-06 · Pasta

[lib/ui/knowledge/widgets/knowledge_directory_page.dart](../../lib/ui/knowledge/widgets/knowledge_directory_page.dart) · 12 KnowledgeDirectoryPage, 37 initState, 139 knowledgeDirectoryLoadFailed, 140 retry, 216 KnowledgeDirectoryBody

**Diário → Pasta.** Risco de perder caminho de volta. Dar destaque a “Referências”, mostrar “Equipe / Projetos” e “Guia de reuniões.md” antes de “Abrir arquivo”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-06.png) · [Alternativa](imagens/03-06-b.png)

### 03-07 · Leitura

[lib/ui/knowledge/widgets/knowledge_file_page.dart](../../lib/ui/knowledge/widgets/knowledge_file_page.dart) · 19 KnowledgeFilePage, 42 initState, 131 sharedFromMemex, 138 downloadFailed, 161 userGuideTitle

**Diário → Leitura.** Risco de linhas longas sem contexto. Dar destaque a “Guia de reuniões”, mostrar “Comece pela decisão.” e “Fontes • 2 registros” antes de “Ver fontes”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-07.png) · [Alternativa](imagens/03-07-b.png)

### 03-08 · Escolher local

[lib/ui/timeline/widgets/location_picker_page.dart](../../lib/ui/timeline/widgets/location_picker_page.dart) · 15 LocationPickerResult, 47 LocationPickerPage, 82 initState, 105 dispose, 311 selectedLocation

**Diário → Escolher local.** Risco de precisão desnecessária. Dar destaque a “Buscar um lugar”, mostrar “Parque central” e “Usar localização aproximada” antes de “Confirmar local”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-08.png) · [Alternativa](imagens/03-08-b.png)

### 03-09 · Mídia

[lib/ui/media_library/widgets/media_library_screen.dart](../../lib/ui/media_library/widgets/media_library_screen.dart) · 19 MediaLibraryScreen, 36 initState, 42 dispose, 78 mediaLibrarySearchHint, 86 mediaLibraryTitle

**Diário → Mídia.** Risco de perder vínculo com registro. Dar destaque a “Maio • 12 arquivos”, mostrar “Foto • Parque central” e “Áudio • Ideias para maio” antes de “Selecionar”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-09.png) · [Alternativa](imagens/03-09-b.png)

### 03-10 · Revisar memória

[lib/ui/memory_review/widgets/memory_review_screen.dart](../../lib/ui/memory_review/widgets/memory_review_screen.dart) · 11 MemoryReviewStrings, 54 MemoryReviewScreen, 65 initState, 295 dispose

**Diário → Revisar memória.** Risco de substituição silenciosa. Dar destaque a “Sugestão de atualização”, mostrar “Antes • Pela manhã” e “Agora • Após as 10h” antes de “Aceitar alteração”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-10.png) · [Alternativa](imagens/03-10-b.png)

### 03-11 · Memória

[lib/ui/memory/widgets/memory_screen.dart](../../lib/ui/memory/widgets/memory_screen.dart) · 23 MemoryScreen, 34 initState, 48 memoryTitle, 63 memoryLoadFailed, 64 retry

**Diário → Memória.** Risco de fato sem procedência. Dar destaque a “O que o Lumen lembra”, mostrar “Prefiro reuniões curtas” e “Origem • Nota de 8 mai” antes de “Revisar memória”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-11.png) · [Alternativa](imagens/03-11-b.png)

### 03-12 · Versões

[lib/ui/revisions/widgets/report_revisions_screen.dart](../../lib/ui/revisions/widgets/report_revisions_screen.dart) · 10 ReportRevisionsScreen, 21 initState, 36 reportRevisionsTitle, 48 reportRevisionsLoadFailed, 49 retry

**Diário → Versões.** Risco de restauração da versão errada. Dar destaque a “Resumo semanal”, mostrar “Atual • 12 mai” e “Anterior • 5 mai” antes de “Comparar versões”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-12.png) · [Alternativa](imagens/03-12-b.png)

### 03-13 · Buscas salvas

[lib/ui/saved_views/widgets/saved_views_screen.dart](../../lib/ui/saved_views/widgets/saved_views_screen.dart) · 13 SavedViewsScreen, 24 initState, 31 savedViewInvalid, 54 delete, 55 savedViewDeleteBody

**Diário → Buscas salvas.** Risco de filtro ativo invisível. Dar destaque a “Meus filtros”, mostrar “Áudios desta semana” e “Trabalho sem etiqueta” antes de “Editar filtros”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-13.png) · [Alternativa](imagens/03-13-b.png)

### 03-14 · Compartilhar

[lib/ui/core/widgets/share_preview_dialog.dart](../../lib/ui/core/widgets/share_preview_dialog.dart) · 7 SharePreviewDialog, 43 sharePreviewTitle, 50 sharePreviewTitle, 58 sharePosterFormat, 59 shareDetailStyle

**Diário → Compartilhar.** Risco de vazar metadados. Dar destaque a “Caminhada no parque”, mostrar “Incluir foto” e “Localização oculta” antes de “Escolher destino”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-14.png) · [Alternativa](imagens/03-14-b.png)

### 03-15 · Etiquetas

[lib/ui/tags/widgets/tag_tree_screen.dart](../../lib/ui/tags/widgets/tag_tree_screen.dart) · 13 TagTreeScreen, 24 initState, 38 tagTreeTitle, 55 tagTreeLoadFailed, 56 retry

**Diário → Etiquetas.** Risco de recuos ilegíveis. Dar destaque a “Minhas etiquetas”, mostrar “Trabalho • 12” e “    Reuniões • 3” antes de “Criar etiqueta”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-15.png) · [Alternativa](imagens/03-15-b.png)

### 03-16 · Novo documento

[lib/ui/thread_document/widgets/thread_documents_section.dart](../../lib/ui/thread_document/widgets/thread_documents_section.dart) · 15 ThreadDocumentsSection, 44 initState, 51 dispose, 94 threadDocFailed, 117 threadDocsSection

**Diário → Novo documento.** Risco de documento sem origem. Dar destaque a “Título do documento”, mostrar “Plano de terça” e “Vincular à conversa” antes de “Criar documento”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-16.png) · [Alternativa](imagens/03-16-b.png)

### 03-17 · Documento

[lib/ui/thread_document/widgets/thread_document_screen.dart](../../lib/ui/thread_document/widgets/thread_document_screen.dart) · 11 ThreadDocumentScreen, 24 initState, 30 dispose, 46 threadDocEdit, 53 threadDocContentLabel

**Diário → Documento.** Risco de perder fio de origem. Dar destaque a “Plano da semana”, mostrar “Origem • Conversa com Lia” e “Três prioridades para hoje” antes de “Voltar à conversa”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-17.png) · [Alternativa](imagens/03-17-b.png)

### 03-18 · Registro

[lib/ui/timeline/widgets/timeline_card_detail_screen.dart](../../lib/ui/timeline/widgets/timeline_card_detail_screen.dart) · 55 TimelineCardDetailScreen, 96 initState, 142 commentAuthorUser, 163 dispose, 222 loadDetailFailedRetryShort

**Diário → Registro.** Risco de origem do resumo incerta. Dar destaque a “Caminhada no parque”, mostrar “07:45 • Nota de voz” e “Lembrei de levar água.” antes de “Ouvir áudio”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-18.png) · [Alternativa](imagens/03-18-b.png)

### 03-19 · Modelos de registro

[lib/ui/timeline/widgets/timeline_template_gallery_page.dart](../../lib/ui/timeline/widgets/timeline_template_gallery_page.dart) · 2 dart, 10 TimelineTemplateGalleryPage, 15 timelineTemplateGallerySections, 20 timelineTemplateGalleryTitle

**Diário → Modelos de registro.** Risco de aplicar sem prévia. Dar destaque a “Diário de viagem”, mostrar “Foto, lugar e relato” e “Prévia • Um dia em Lisboa” antes de “Usar modelo”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-19.png) · [Alternativa](imagens/03-19-b.png)

### 03-20 · Diário

[lib/ui/timeline/widgets/timeline_screen.dart](../../lib/ui/timeline/widgets/timeline_screen.dart) · 45 TimelineScreen, 67 TimelineScreenState, 77 scrollToTopAndRefresh, 95 initState, 130 fitnessDismissTitle

**Diário → Diário.** Risco de cartões extensos ocultam o dia. Dar destaque a “Terça, 12 de maio”, mostrar “08:20   Ideias para maio” e “07:45   Caminhada no parque” antes de “Novo registro”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-20.png) · [Alternativa](imagens/03-20-b.png)

### 03-21 · Temas

[lib/ui/topics/widgets/topics_screen.dart](../../lib/ui/topics/widgets/topics_screen.dart) · 15 TopicsScreen, 26 initState, 49 topicsTitle, 56 topicNew, 68 topicsLoadFailed

**Diário → Temas.** Risco de confundir inferência com tag. Dar destaque a “Assuntos recorrentes”, mostrar “Viagem • 8 registros” e “Trabalho • 6 registros” antes de “Explorar tema”. Em “Nada para mostrar”, oferecer “Alterar seleção” sem repetir a operação.

[Principal](imagens/03-21.png) · [Alternativa](imagens/03-21-b.png)

## F04 · Caixa

### 04-01 · Entrega do aviso

Nova superfície proposta

**Caixa → Entrega do aviso.** Risco de tratar publicação como leitura. Dar destaque a “Salva às 09:04”, mostrar “Canal de persona bloqueado” e “Leitura não confirmada” antes de “Abrir canal”. Em “Avisos pausados”, oferecer “Ver preferências” sem repetir a operação.

[Principal](imagens/04-01.png) · [Alternativa](imagens/04-01-b.png)

### 04-02 · Caixa

Nova superfície proposta

**Caixa → Caixa.** Risco de perder aviso dispensado. Dar destaque a “Novidades”, mostrar “Lia • Há 12 min” e “Resumo semanal pronto” antes de “Abrir conversa”. Em “Avisos pausados”, oferecer “Ver preferências” sem repetir a operação.

[Principal](imagens/04-02.png) · [Alternativa](imagens/04-02-b.png)

### 04-03 · Testar notificação

Nova superfície proposta

**Caixa → Testar notificação.** Risco de atribuir leitura ao sistema. Dar destaque a “Teste local enviado”, mostrar “Android aceitou o pedido” e “Não vi o aviso” antes de “Confirmar que vi”. Em “Avisos pausados”, oferecer “Ver preferências” sem repetir a operação.

[Principal](imagens/04-03.png) · [Alternativa](imagens/04-03-b.png)

### 04-04 · Assistente ativo

[lib/ui/todo/widgets/active_assistant_settings_page.dart](../../lib/ui/todo/widgets/active_assistant_settings_page.dart) · 8 ActiveAssistantSettingsPage, 30 initState, 104 Function, 143 activeAssistantSettingsTitle, 155 todoLoadFailed

**Caixa → Assistente ativo.** Risco de avisos sobrepostos. Dar destaque a “Quando me avisar”, mostrar “Somente tarefas com prazo” e “Silêncio • 21h a 8h” antes de “Salvar regras”. Em “Avisos pausados”, oferecer “Ver preferências” sem repetir a operação.

[Principal](imagens/04-04.png) · [Alternativa](imagens/04-04-b.png)

### 04-05 · Assistente

[lib/ui/todo/widgets/active_assistant_sheet.dart](../../lib/ui/todo/widgets/active_assistant_sheet.dart) · 20 showActiveAssistantSheet, 26 Function, 45 ActiveAssistantSheet, 59 Function, 70 initState

**Caixa → Assistente.** Risco de interrupção sem saída. Dar destaque a “Próxima ação”, mostrar “Pauta vence em 20 min” e “Adiar por 10 min” antes de “Abrir tarefa”. Em “Avisos pausados”, oferecer “Ver preferências” sem repetir a operação.

[Principal](imagens/04-05.png) · [Alternativa](imagens/04-05-b.png)

### 04-06 · Análise

[lib/ui/insight/widgets/insight_detail_page.dart](../../lib/ui/insight/widgets/insight_detail_page.dart) · 20 InsightDetailPage, 22 Function, 48 initState, 71 insightUnavailableMessage, 72 loadDetailFailedRetry

**Caixa → Análise.** Risco de confundir correlação com conselho. Dar destaque a “Manhãs mais livres”, mostrar “3 manhãs sem reuniões” e “Ver os 5 dias analisados” antes de “Planejar um bloco”. Em “Avisos pausados”, oferecer “Ver preferências” sem repetir a operação.

[Principal](imagens/04-06.png) · [Alternativa](imagens/04-06-b.png)

### 04-07 · Modelos de análise

[lib/ui/insight/widgets/insight_template_gallery_page.dart](../../lib/ui/insight/widgets/insight_template_gallery_page.dart) · 9 operationFailed, 11 InsightTemplateGalleryPage, 16 insightTemplateGalleryItems, 21 insightTemplateGalleryTitle

**Caixa → Modelos de análise.** Risco de custo e dados pouco claros. Dar destaque a “Revisão semanal”, mostrar “Usa tarefas e diário” e “Período • Últimos 7 dias” antes de “Gerar prévia”. Em “Avisos pausados”, oferecer “Ver preferências” sem repetir a operação.

[Principal](imagens/04-07.png) · [Alternativa](imagens/04-07-b.png)

### 04-08 · Insights

[lib/ui/insight/widgets/insight_screen.dart](../../lib/ui/insight/widgets/insight_screen.dart) · 17 InsightScreen, 42 unpinned, 43 pinnedStyle, 50 operationFailed, 60 sortUpdated

**Caixa → Insights.** Risco de número sem denominador. Dar destaque a “Sua semana”, mostrar “4 de 5 tarefas concluídas” e “Base • 5 tarefas locais” antes de “Ver análise”. Em “Avisos pausados”, oferecer “Ver preferências” sem repetir a operação.

[Principal](imagens/04-08.png) · [Alternativa](imagens/04-08-b.png)

### 04-09 · Diagnóstico

[lib/ui/todo/widgets/reminder_diagnosis_page.dart](../../lib/ui/todo/widgets/reminder_diagnosis_page.dart) · 14 ReminderDiagnosisPage, 47 initState, 54 dispose, 60 didChangeAppLifecycleState, 104 reminderTestTitle

**Caixa → Diagnóstico.** Risco de confundir permissão com entrega. Dar destaque a “Lembretes aproximados”, mostrar “Canal de tarefas ativo” e “Horário exato indisponível” antes de “Ver ajustes Android”. Em “Canal desativado”, oferecer “Abrir canal” sem repetir a operação.

[Principal](imagens/04-09.png) · [Alternativa](imagens/04-09-b.png)

## F05 · Personas

### 05-01 · Contato da Lia

Nova superfície proposta

**Personas → Contato da Lia.** Risco de fadiga de alertas. Dar destaque a “Sugestões pessoais”, mostrar “No máximo uma por dia” e “Pausar por 7 dias” antes de “Salvar preferência”. Em “Contato pausado”, oferecer “Reativar contato” sem repetir a operação.

[Principal](imagens/05-01.png) · [Alternativa](imagens/05-01-b.png)

### 05-02 · Por que recebi?

Nova superfície proposta

**Personas → Por que recebi?.** Risco de inferência opaca. Dar destaque a “A pauta vence hoje”, mostrar “Fonte • Tarefa das 09:30” e “Não sugerir de novo” antes de “Marcar como útil”. Em “Contato pausado”, oferecer “Reativar contato” sem repetir a operação.

[Principal](imagens/05-02.png) · [Alternativa](imagens/05-02-b.png)

### 05-03 · Imagem da persona

[lib/ui/core/widgets/avatar_picker.dart](../../lib/ui/core/widgets/avatar_picker.dart) · 26 pickAvatarImageFromGallery, 39 showAvatarPicker, 42 Function, 64 Function, 93 chooseAvatar

**Personas → Imagem da persona.** Risco de substituição acidental. Dar destaque a “Foto da Lia”, mostrar “Escolher da galeria” e “Remover foto” antes de “Aplicar imagem”. Em “Contato pausado”, oferecer “Reativar contato” sem repetir a operação.

[Principal](imagens/05-03.png) · [Alternativa](imagens/05-03-b.png)

### 05-04 · Editar persona

[lib/ui/character/widgets/character_config_screen.dart](../../lib/ui/character/widgets/character_config_screen.dart) · 25 operationFailed, 26 unknownError, 30 CharacterConfigScreen, 41 initState, 49 didUpdateWidget

**Personas → Editar persona.** Risco de estilo confundido com poderes. Dar destaque a “Lia”, mostrar “Função • Organizar o dia” e “Tom • Direto e gentil” antes de “Salvar persona”. Em “Contato pausado”, oferecer “Reativar contato” sem repetir a operação.

[Principal](imagens/05-04.png) · [Alternativa](imagens/05-04-b.png)

### 05-05 · Personas

[lib/ui/character/widgets/character_config_screen.dart](../../lib/ui/character/widgets/character_config_screen.dart) · 25 operationFailed, 26 unknownError, 30 CharacterConfigScreen, 41 initState, 49 didUpdateWidget

**Personas → Personas.** Risco de papel pouco explícito. Dar destaque a “Lia • Organização”, mostrar “Mensagens diárias ativas” e “Editar estilo e limites” antes de “Conversar”. Em “Contato pausado”, oferecer “Reativar contato” sem repetir a operação.

[Principal](imagens/05-05.png) · [Alternativa](imagens/05-05-b.png)

### 05-06 · Lia

[lib/ui/character/widgets/persona_chat_screen.dart](../../lib/ui/character/widgets/persona_chat_screen.dart) · 59 PersonaChatScreen, 87 initState, 134 dispose, 268 sendBack, 282 switchCompanion

**Personas → Lia.** Risco de ação automática implícita. Dar destaque a “Bom dia!”, mostrar “A pauta vence em 20 min.” e “Quer reservar um bloco?” antes de “Revisar sugestão”. Em “Contato pausado”, oferecer “Reativar contato” sem repetir a operação.

[Principal](imagens/05-06.png) · [Alternativa](imagens/05-06-b.png)

### 05-07 · Semana da Lia

[lib/ui/settings/widgets/persona_weekly_metrics_page.dart](../../lib/ui/settings/widgets/persona_weekly_metrics_page.dart) · 10 Function, 11 Function, 17 PersonaWeeklyMetricsPage, 36 initState, 48 personaWeeklyMetricsCopiedSnackbar

**Personas → Semana da Lia.** Risco de volume confundido com valor. Dar destaque a “3 mensagens”, mostrar “2 marcadas como úteis” e “1 dispensada” antes de “Ajustar frequência”. Em “Contato pausado”, oferecer “Reativar contato” sem repetir a operação.

[Principal](imagens/05-07.png) · [Alternativa](imagens/05-07-b.png)

### 05-08 · Importar persona

[lib/ui/character/widgets/tavern_import_screen.dart](../../lib/ui/character/widgets/tavern_import_screen.dart) · 13 TavernImportScreen, 24 Function, 25 Function, 29 Function, 34 Function

**Personas → Importar persona.** Risco de confiar em prompt externo. Dar destaque a “Prévia • Lia”, mostrar “Instruções externas” e “Sem acesso a ferramentas” antes de “Revisar importação”. Em “Contato pausado”, oferecer “Reativar contato” sem repetir a operação.

[Principal](imagens/05-08.png) · [Alternativa](imagens/05-08-b.png)

## F06 · Dispositivos

### 06-01 · Conflito

Nova superfície proposta

**Dispositivos → Conflito.** Risco de perder mudança concorrente. Dar destaque a “Duas edições da pauta”, mostrar “Celular • 09:30” e “Notebook • 10:00” antes de “Escolher versão”. Em “Versão desatualizada”, oferecer “Recomparar” sem repetir a operação.

[Principal](imagens/06-01.png) · [Alternativa](imagens/06-01-b.png)

### 06-02 · Dispositivos

Nova superfície proposta

**Dispositivos → Dispositivos.** Risco de estado online enganoso. Dar destaque a “Notebook autorizado”, mostrar “Última troca • 09:14” e “2 alterações na fila” antes de “Revisar acesso”. Em “Notebook offline”, oferecer “Reconectar” sem repetir a operação.

[Principal](imagens/06-02.png) · [Alternativa](imagens/06-02-b.png)

### 06-03 · Confirmar vínculo

Nova superfície proposta

**Dispositivos → Confirmar vínculo.** Risco de vincular PC incorreto. Dar destaque a “Notebook da sala”, mostrar “Confira o código nas telas” e “482 915 • Expira em 1 min” antes de “Confirmar aparelho”. Em “Notebook offline”, oferecer “Reconectar” sem repetir a operação.

[Principal](imagens/06-03.png) · [Alternativa](imagens/06-03-b.png)

### 06-04 · Conectar Lumen

[lib/ui/lumen/widgets/lumen_pairing_page.dart](../../lib/ui/lumen/widgets/lumen_pairing_page.dart) · 11 LumenPairingPage, 31 initState, 48 handleCode, 61 lumenPairingScannerTitle, 109 lumenPairingScanQr

**Dispositivos → Conectar Lumen.** Risco de QR pequeno no PC. Dar destaque a “Abra o Lumen no PC”, mostrar “Leia o QR do computador” e “Usar link temporário” antes de “Ler código”. Em “Código expirado”, oferecer “Ler novo código” sem repetir a operação.

[Principal](imagens/06-04.png) · [Alternativa](imagens/06-04-b.png)

## F07 · Conversas

### 07-01 · Histórico do PC

Nova superfície proposta

**Conversas → Histórico do PC.** Risco de reexecutar ao abrir. Dar destaque a “Conversa arquivada”, mostrar “Resumo de ontem” e “Leitura • Sem execução” antes de “Ver mensagens”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-01.png) · [Alternativa](imagens/07-01-b.png)

### 07-02 · Lumen no PC

Nova superfície proposta

**Conversas → Lumen no PC.** Risco de cancelamento incerto. Dar destaque a “Notebook • Ao vivo”, mostrar “Você • Organize as ideias” e “Preparando resposta…” antes de “Interromper”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-02.png) · [Alternativa](imagens/07-02-b.png)

### 07-03 · Missão

Nova superfície proposta

**Conversas → Missão.** Risco de execução tardia. Dar destaque a “Preparar resumo”, mostrar “Aguardando o notebook” e “Expira hoje às 18h” antes de “Solicitar cancelamento”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-03.png) · [Alternativa](imagens/07-03-b.png)

### 07-04 · Resultado da missão

Nova superfície proposta

**Conversas → Resultado da missão.** Risco de aceitar sem evidência. Dar destaque a “Resumo disponível”, mostrar “Notebook • Concluída” e “2 fontes compartilhadas” antes de “Revisar resultado”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-04.png) · [Alternativa](imagens/07-04-b.png)

### 07-05 · Revisão

Nova superfície proposta

**Conversas → Revisão.** Risco de aceite remoto indevido. Dar destaque a “Criar tarefa local?”, mostrar “Revisar pauta amanhã” e “Origem • Conversa no PC” antes de “Confirmar criação”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-05.png) · [Alternativa](imagens/07-05-b.png)

### 07-06 · Conversa

[lib/ui/chat/widgets/agent_chat_dialog.dart](../../lib/ui/chat/widgets/agent_chat_dialog.dart) · 65 ChatDisplayItem, 69 UserMessageItem, 83 AIMessageItem, 99 ThinkingItem, 106 ToolCallItem

**Conversas → Conversa.** Risco de motor ativo ambíguo. Dar destaque a “Lumen no celular”, mostrar “Você • Resuma meu dia” e “Há duas reuniões hoje.” antes de “Escrever mensagem”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-06.png) · [Alternativa](imagens/07-06-b.png)

### 07-07 · Conversas

[lib/ui/chat/widgets/chat_history_screen.dart](../../lib/ui/chat/widgets/chat_history_screen.dart) · 31 yesterdayAt, 37 daysAgo, 43 ChatHistoryScreen, 61 initState, 68 loadSessionListFailed

**Conversas → Conversas.** Risco de misturar origens. Dar destaque a “Recentes”, mostrar “Lia • Plano de terça” e “Lumen • Resumo do dia” antes de “Buscar conversa”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-07.png) · [Alternativa](imagens/07-07-b.png)

### 07-08 · Conversa por voz

[lib/ui/chat/widgets/duplex_voice_screen.dart](../../lib/ui/chat/widgets/duplex_voice_screen.dart) · 14 DuplexVoiceScreen, 38 initState, 47 didChangeAppLifecycleState, 56 dispose, 71 duplexTitle

**Conversas → Conversa por voz.** Risco de gravação imperceptível. Dar destaque a “Ouvindo…”, mostrar “Como está minha agenda?” e “Microfone ativo” antes de “Parar de ouvir”. Em “Microfone bloqueado”, oferecer “Digitar mensagem” sem repetir a operação.

[Principal](imagens/07-08.png) · [Alternativa](imagens/07-08-b.png)

### 07-09 · Conversa rápida

[lib/ui/floating_chat/widgets/floating_chat_screen.dart](../../lib/ui/floating_chat/widgets/floating_chat_screen.dart) · 17 FloatingChatScreen, 29 Function, 80 noConversations, 86 floatingOpenInApp, 90 close

**Conversas → Conversa rápida.** Risco de perder contexto ao expandir. Dar destaque a “Consulta local”, mostrar “Qual é a próxima tarefa?” e “Revisar pauta às 09:30” antes de “Abrir conversa”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-09.png) · [Alternativa](imagens/07-09-b.png)

### 07-10 · Abrir assistente

[lib/ui/chat/widgets/open_super_agent_dialog.dart](../../lib/ui/chat/widgets/open_super_agent_dialog.dart) · 57 latestSuperAgentSessionId, 104 openSuperAgentDialog, 136 sessionIdFuture

**Conversas → Abrir assistente.** Risco de modo de escrita pouco claro. Dar destaque a “Escolha o contexto”, mostrar “Consulta • Só leitura” e “Assistente • Com revisão” antes de “Continuar”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-10.png) · [Alternativa](imagens/07-10-b.png)

### 07-11 · Revisar envio

[lib/ui/chat/widgets/send_confirmation_view.dart](../../lib/ui/chat/widgets/send_confirmation_view.dart) · 8 SendConfirmationView, 41 selectedFiles, 45 plainTextFile, 70 sendLeavesDeviceTitle, 76 noTimestampsFound

**Conversas → Revisar envio.** Risco de anexo inesperado. Dar destaque a “Mensagem para o modelo”, mostrar “Texto e uma imagem” e “Retirar anexo” antes de “Confirmar envio”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-11.png) · [Alternativa](imagens/07-11-b.png)

### 07-12 · Editar resumo

[lib/ui/chat/widgets/session_report_view.dart](../../lib/ui/chat/widgets/session_report_view.dart) · 8 SessionReportView, 23 Function, 24 Function, 31 Function, 36 Function

**Conversas → Editar resumo.** Risco de reescrever evidência. Dar destaque a “Ajustar decisão”, mostrar “Reunião às 10h” e “Preservar transcrição” antes de “Salvar ajuste”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-12.png) · [Alternativa](imagens/07-12-b.png)

### 07-13 · Resumo da conversa

[lib/ui/chat/widgets/session_report_screen.dart](../../lib/ui/chat/widgets/session_report_screen.dart) · 17 SessionReportScreen, 44 initState, 57 sessionReportTitle, 64 reportRevisionsTitle, 80 correctionsOpen

**Conversas → Resumo da conversa.** Risco de resumo tomado como execução. Dar destaque a “Plano de terça”, mostrar “2 decisões • 1 sugestão” e “Ver transcrição” antes de “Revisar tarefa”. Em “Conexão interrompida”, oferecer “Ver histórico” sem repetir a operação.

[Principal](imagens/07-13.png) · [Alternativa](imagens/07-13-b.png)

## F08 · Conexões

### 08-01 · Conta conectada

Nova superfície proposta

**Conexões → Conta conectada.** Risco de conta ativa invisível. Dar destaque a “Acesso concedido”, mostrar “Última consulta • Agora” e “Remover conexão” antes de “Ver itens recentes”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-01.png) · [Alternativa](imagens/08-01-b.png)

### 08-02 · Revisar acesso

Nova superfície proposta

**Conexões → Revisar acesso.** Risco de enviar conteúdo ao modelo. Dar destaque a “Destino • Neste aparelho”, mostrar “Somente item escolhido” e “IA desativada” antes de “Autorizar leitura”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-02.png) · [Alternativa](imagens/08-02-b.png)

### 08-03 · Google Drive

Nova superfície proposta

**Conexões → Google Drive.** Risco de indexação involuntária. Dar destaque a “Selecionar arquivo”, mostrar “Pauta de maio.pdf” e “Só vincular referência” antes de “Abrir seletor”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-03.png) · [Alternativa](imagens/08-03-b.png)

### 08-04 · GitHub

Nova superfície proposta

**Conexões → GitHub.** Risco de acesso à organização inteira. Dar destaque a “Repositórios selecionados”, mostrar “Issues e PRs • Leitura” e “Sem código-fonte” antes de “Escolher repositórios”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-04.png) · [Alternativa](imagens/08-04-b.png)

### 08-05 · Gmail

Nova superfície proposta

**Conexões → Gmail.** Risco de leitura integral desnecessária. Dar destaque a “Cabeçalhos de e-mail”, mostrar “Sem permissão de envio” e “Revogar a qualquer hora” antes de “Conectar Gmail”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-05.png) · [Alternativa](imagens/08-05-b.png)

### 08-06 · Outlook

Nova superfície proposta

**Conexões → Outlook.** Risco de acesso amplo à caixa. Dar destaque a “Assuntos e remetentes”, mostrar “Sem corpo nem anexos” e “Abrir no Outlook” antes de “Conectar conta”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-06.png) · [Alternativa](imagens/08-06-b.png)

### 08-07 · Desconectar

Nova superfície proposta

**Conexões → Desconectar.** Risco de retenção invisível. Dar destaque a “Gmail neste aparelho”, mostrar “Remover cache local” e “Manter tarefas confirmadas” antes de “Desconectar Gmail”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-07.png) · [Alternativa](imagens/08-07-b.png)

### 08-08 · Conexões

Nova superfície proposta

**Conexões → Conexões.** Risco de consentimento genérico. Dar destaque a “Contas e arquivos”, mostrar “Outlook e Gmail” e “Drive e GitHub” antes de “Escolher serviço”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-08.png) · [Alternativa](imagens/08-08-b.png)

### 08-09 · Item externo

Nova superfície proposta

**Conexões → Item externo.** Risco de duplicar tarefa por reimportação. Dar destaque a “Revisão solicitada”, mostrar “GitHub • PR 42” e “Abrir no aplicativo” antes de “Propor tarefa”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-09.png) · [Alternativa](imagens/08-09-b.png)

### 08-10 · Google Agenda

[lib/ui/calendar/widgets/google_agenda_section.dart](../../lib/ui/calendar/widgets/google_agenda_section.dart) · 6 GoogleAgendaSection, 23 googleAgendaNotConfigured, 24 googleAgendaNotConnected, 25 googleAgendaReconnect, 26 googleAgendaOffline

**Conexões → Google Agenda.** Risco de confundir conta com Gmail. Dar destaque a “Calendário vinculado”, mostrar “Somente leitura” e “Última atualização • 09:00” antes de “Gerenciar acesso”. Em “Acesso não concedido”, oferecer “Rever acesso” sem repetir a operação.

[Principal](imagens/08-10.png) · [Alternativa](imagens/08-10-b.png)

## F09 · Ajustes

### 09-01 · Atividade

[lib/ui/agent_activity/widgets/agent_activity_screen.dart](../../lib/ui/agent_activity/widgets/agent_activity_screen.dart) · 9 AgentActivityScreen, 27 initState, 41 activityMenu, 43 activityUpdatedNow, 60 activityLoadFailed

**Ajustes → Atividade.** Risco de fila sem resultado legível. Dar destaque a “Hoje • 09:12”, mostrar “Resumo concluído” e “Indexação em espera” antes de “Ver execução”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-01.png) · [Alternativa](imagens/09-01-b.png)

### 09-02 · Motores e agentes

[lib/ui/settings/widgets/agent_config_list_page.dart](../../lib/ui/settings/widgets/agent_config_list_page.dart) · 11 AgentConfigListPage, 29 initState, 58 loadDataFailed, 72 updateSuccess, 78 saveConfigFailed

**Ajustes → Motores e agentes.** Risco de nomes internos opacos. Dar destaque a “Agentes ativos”, mostrar “Diário • Modelo local” e “Memória • Sob demanda” antes de “Ajustar agente”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-02.png) · [Alternativa](imagens/09-02-b.png)

### 09-03 · Estado do agente

[lib/ui/settings/widgets/agent_state_viewer_page.dart](../../lib/ui/settings/widgets/agent_state_viewer_page.dart) · 9 AgentStateViewerPage, 44 initState, 53 dispose, 162 agentStates

**Ajustes → Estado do agente.** Risco de expor prompt privado. Dar destaque a “Última execução”, mostrar “Resumo • 09:10” e “Detalhes pessoais ocultos” antes de “Ver etapas”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-03.png) · [Alternativa](imagens/09-03-b.png)

### 09-04 · Configurar IA

[lib/ui/settings/widgets/ai_service_setup_page.dart](../../lib/ui/settings/widgets/ai_service_setup_page.dart) · 15 AiServiceSetupPage, 36 initState, 45 dispose, 118 aiModelHubTitle, 124 skipForNow

**Ajustes → Configurar IA.** Risco de enviar dados sem aviso. Dar destaque a “Escolha o provedor”, mostrar “Local • Ollama” e “Nuvem • Conta própria” antes de “Testar conexão”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-04.png) · [Alternativa](imagens/09-04-b.png)

### 09-05 · Processamento

[lib/ui/settings/widgets/async_task_list_page.dart](../../lib/ui/settings/widgets/async_task_list_page.dart) · 10 operationFailed, 12 AsyncTaskListPage, 28 initState, 35 dispose, 123 asyncTaskList

**Ajustes → Processamento.** Risco de repetir trabalho já salvo. Dar destaque a “1 pendência”, mostrar “Gerar resumo • Em pausa” e “Sem conexão” antes de “Tentar novamente”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-05.png) · [Alternativa](imagens/09-05-b.png)

### 09-06 · Confirmar restauração

[lib/ui/settings/widgets/backup_restore_confirm_dialog.dart](../../lib/ui/settings/widgets/backup_restore_confirm_dialog.dart) · 6 BackupRestoreConfirmDialog, 22 confirmRestore, 30 confirmRestoreFreshInstallMessage, 31 confirmRestoreMessage, 36 backupImportSourceVersion

**Ajustes → Confirmar restauração.** Risco de perda de dados recentes. Dar destaque a “Cópia de 10 mai”, mostrar “42 registros na cópia” e “Revisar diferenças” antes de “Revisar substituição”. Em “Cópia incompatível”, oferecer “Escolher outra cópia” sem repetir a operação.

[Principal](imagens/09-06.png) · [Alternativa](imagens/09-06-b.png)

### 09-07 · Cópias de segurança

[lib/ui/settings/widgets/backup_restore_page.dart](../../lib/ui/settings/widgets/backup_restore_page.dart) · 17 dart, 24 Function, 30 Function, 32 Function, 37 Function

**Ajustes → Cópias de segurança.** Risco de confundir sync com backup. Dar destaque a “Última cópia • 10 mai”, mostrar “Destino • Neste celular” e “Restaurar uma cópia” antes de “Criar cópia”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-07.png) · [Alternativa](imagens/09-07-b.png)

### 09-08 · Agente personalizado

[lib/ui/settings/widgets/custom_agent_config_page.dart](../../lib/ui/settings/widgets/custom_agent_config_page.dart) · 14 CustomAgentConfigPage, 33 initState, 52 loadFailed, 69 loadFailed, 85 deleteAgent

**Ajustes → Agente personalizado.** Risco de privilégios implícitos. Dar destaque a “Revisor de notas”, mostrar “Leitura • Diário” e “Escrita desativada” antes de “Revisar permissões”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-08.png) · [Alternativa](imagens/09-08-b.png)

### 09-09 · Importar

[lib/ui/settings/widgets/data_import_page.dart](../../lib/ui/settings/widgets/data_import_page.dart) · 8 DataImportPage, 29 dataImportSuccess, 38 dataImportOnlyStored, 47 dataImportQueued, 58 dataImportQueued

**Ajustes → Importar.** Risco de duplicação em lote. Dar destaque a “Arquivo selecionado”, mostrar “12 notas • 2 repetidas” e “Ignorar duplicadas” antes de “Revisar notas”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-09.png) · [Alternativa](imagens/09-09-b.png)

### 09-10 · Armazenamento

[lib/ui/settings/widgets/data_storage_page.dart](../../lib/ui/settings/widgets/data_storage_page.dart) · 18 DataStoragePage, 28 Function, 31 Function, 34 Function, 37 Function

**Ajustes → Armazenamento.** Risco de limpeza irreversível. Dar destaque a “Neste aparelho”, mostrar “Mídia • 240 MB” e “Ver pasta atual” antes de “Gerenciar espaço”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-10.png) · [Alternativa](imagens/09-10-b.png)

### 09-11 · Ferramentas internas

[lib/ui/settings/widgets/debug_settings_page.dart](../../lib/ui/settings/widgets/debug_settings_page.dart) · 16 DebugSettingsPage, 17 Function, 18 Function, 19 Function, 20 Function

**Ajustes → Ferramentas internas.** Risco de dados sensíveis em exportação. Dar destaque a “Diagnóstico local”, mostrar “Eventos recentes” e “Ocultar conteúdo pessoal” antes de “Inspecionar”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-11.png) · [Alternativa](imagens/09-11-b.png)

### 09-12 · Depuração

[lib/ui/settings/widgets/debug_settings_screen.dart](../../lib/ui/settings/widgets/debug_settings_screen.dart) · 15 DebugSettingsActionScope, 37 DebugSettingsScreen, 78 initState, 86 didUpdateWidget, 101 dispose

**Ajustes → Depuração.** Risco de modo persistente esquecido. Dar destaque a “Sessão de teste”, mostrar “Logs detalhados inativos” e “Somente nesta sessão” antes de “Abrir ferramentas”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-12.png) · [Alternativa](imagens/09-12-b.png)

### 09-13 · Placa

[lib/ui/esp32/widgets/esp32_board_page.dart](../../lib/ui/esp32/widgets/esp32_board_page.dart) · 16 Esp32BoardPage, 38 initState, 45 didChangeAppLifecycleState, 53 dispose, 66 handleCode

**Ajustes → Placa.** Risco de confundir broker e relay. Dar destaque a “Mochi • MQTT”, mostrar “Último sinal há 2 min” e “Envio de avisos desligado” antes de “Testar conexão”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-13.png) · [Alternativa](imagens/09-13-b.png)

### 09-14 · Laboratório

[lib/ui/settings/widgets/experimental_lab_page.dart](../../lib/ui/settings/widgets/experimental_lab_page.dart) · 6 ExperimentalLabPage, 21 experimentalLab, 31 experimentalLabDescription

**Ajustes → Laboratório.** Risco de ativar sem contexto. Dar destaque a “Recursos em teste”, mostrar “Voz experimental” e “Desativado por padrão” antes de “Ver riscos”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-14.png) · [Alternativa](imagens/09-14-b.png)

### 09-15 · Localização

[lib/ui/settings/widgets/location_context_settings_page.dart](../../lib/ui/settings/widgets/location_context_settings_page.dart) · 10 Function, 12 Function, 13 Function, 15 LocationContextSettingsPage, 49 initState

**Ajustes → Localização.** Risco de coleta contínua. Dar destaque a “Contexto de lugar”, mostrar “Somente durante o uso” e “Não guardar coordenadas” antes de “Salvar preferência”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-15.png) · [Alternativa](imagens/09-15-b.png)

### 09-16 · Registros técnicos

[lib/ui/settings/widgets/log_viewer_page.dart](../../lib/ui/settings/widgets/log_viewer_page.dart) · 10 LogViewerPage, 40 initState, 52 dispose, 222 logViewer, 226 close

**Ajustes → Registros técnicos.** Risco de copiar segredos. Dar destaque a “Filtrar por serviço”, mostrar “09:12   Sync concluído” e “09:14   Sem rede” antes de “Copiar sem dados pessoais”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-16.png) · [Alternativa](imagens/09-16-b.png)

### 09-17 · Histórico da conta

[lib/ui/settings/widgets/memex_auth_section.dart](../../lib/ui/settings/widgets/memex_auth_section.dart) · 16 MemexAuthSection, 17 Function, 67 memexTopUpEstimatedRecords, 73 memexTopUpPlanStarter, 75 memexTopUpPlanEveryday

**Ajustes → Histórico da conta.** Risco de expor identificador. Dar destaque a “Atividade da conta”, mostrar “Sessão atual” e “Ocultar identificação” antes de “Fechar histórico”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-17.png) · [Alternativa](imagens/09-17-b.png)

### 09-18 · Capacidades

[lib/ui/settings/widgets/model_capability_matrix_view.dart](../../lib/ui/settings/widgets/model_capability_matrix_view.dart) · 7 ModelCapabilityMatrixView, 35 capabilityMissingWarning, 51 testTypeText, 52 testTypeStreaming, 53 testTypeJson

**Ajustes → Capacidades.** Risco de capacidade incompatível. Dar destaque a “Modelo local”, mostrar “Texto • Disponível” e “Visão • Indisponível” antes de “Trocar modelo”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-18.png) · [Alternativa](imagens/09-18-b.png)

### 09-19 · Editar modelo

[lib/ui/settings/widgets/model_config_edit_page.dart](../../lib/ui/settings/widgets/model_config_edit_page.dart) · 20 ModelConfigEditPage, 78 initState, 236 didChangeAppLifecycleState, 250 authorizationCancelled, 271 oauthHintTitle

**Ajustes → Editar modelo.** Risco de erro só após salvar. Dar destaque a “Modelo local”, mostrar “Endereço do servidor” e “Credencial protegida” antes de “Testar modelo”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-19.png) · [Alternativa](imagens/09-19-b.png)

### 09-20 · Modelos

[lib/ui/settings/widgets/model_config_list_page.dart](../../lib/ui/settings/widgets/model_config_list_page.dart) · 13 ModelConfigListPage, 41 providerOpenAiApiKey, 43 providerOpenAiResponses, 45 providerChatGptOauth, 47 providerClaudeApiKey

**Ajustes → Modelos.** Risco de padrão incerto. Dar destaque a “Padrão • Local”, mostrar “Texto • Configurado” e “Voz • Sem modelo” antes de “Adicionar modelo”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-20.png) · [Alternativa](imagens/09-20-b.png)

### 09-21 · Uso da IA

[lib/ui/settings/widgets/model_stats_page.dart](../../lib/ui/settings/widgets/model_stats_page.dart) · 15 Function, 20 ModelStatsPage, 53 initState, 67 dispose, 106 loadStatsFailed

**Ajustes → Uso da IA.** Risco de custo ausente parecer zero. Dar destaque a “Últimos 7 dias”, mostrar “24 consultas” e “Custo não informado” antes de “Ver por modelo”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-21.png) · [Alternativa](imagens/09-21-b.png)

### 09-22 · Perfil

[lib/ui/settings/widgets/personal_center_screen.dart](../../lib/ui/settings/widgets/personal_center_screen.dart) · 20 PersonalCenterScreen, 35 initState, 53 notSet, 148 settingsSearchPlaceholder, 160 close

**Ajustes → Perfil.** Risco de misturar identidade e sistema. Dar destaque a “Meu espaço”, mostrar “Personas e preferências” e “Conexões e dispositivos” antes de “Abrir ajustes”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-22.png) · [Alternativa](imagens/09-22-b.png)

### 09-23 · Reprocessar

[lib/ui/settings/widgets/reprocess_cards_dialog.dart](../../lib/ui/settings/widgets/reprocess_cards_dialog.dart) · 5 ReprocessCardsDebugOptions, 92 showReprocessCardsDialog, 101 ReprocessCardsDialog, 118 reprocessCards, 124 selectDateRangeOptional

**Ajustes → Reprocessar.** Risco de custo inesperado. Dar destaque a “8 registros selecionados”, mostrar “Usa o modelo configurado” e “Manter originais” antes de “Revisar lote”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-23.png) · [Alternativa](imagens/09-23-b.png)

### 09-24 · Buscar ajuste

[lib/ui/settings/widgets/settings_search_screen.dart](../../lib/ui/settings/widgets/settings_search_screen.dart) · 8 SettingsSearchScreen, 21 initState, 28 dispose, 41 sendBack, 61 settingsSearchPlaceholder

**Ajustes → Buscar ajuste.** Risco de destino sem categoria. Dar destaque a “Avisos”, mostrar “Notificações de tarefas” e “Mensagens de personas” antes de “Ver todos os resultados”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-24.png) · [Alternativa](imagens/09-24-b.png)

### 09-25 · Ajustes

[lib/ui/settings/widgets/settings_page.dart](../../lib/ui/settings/widgets/settings_page.dart) · 42 SettingsPage, 53 Function, 74 initState, 84 dispose, 130 chooseLanguage

**Ajustes → Ajustes.** Risco de opções técnicas prioritárias. Dar destaque a “Preferências”, mostrar “Privacidade e acesso” e “Dados e conexões” antes de “Buscar ajuste”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-25.png) · [Alternativa](imagens/09-25-b.png)

### 09-26 · Habilidades

[lib/ui/settings/widgets/skills_management_page.dart](../../lib/ui/settings/widgets/skills_management_page.dart) · 18 SkillsManagementPage, 35 initState, 53 skillsUserNotFound, 75 skillsDirectoryLoadFailed, 111 skillsDirectoryLoadFailed

**Ajustes → Habilidades.** Risco de poder de escrita oculto. Dar destaque a “Disponíveis para a IA”, mostrar “Pesquisar notas • Leitura” e “Criar tarefa • Revisão” antes de “Ver acessos”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-26.png) · [Alternativa](imagens/09-26-b.png)

### 09-27 · Permissões

[lib/ui/settings/widgets/system_authorization_page.dart](../../lib/ui/settings/widgets/system_authorization_page.dart) · 8 SystemAuthorizationPage, 31 initState, 40 dispose, 90 permissionRequestError, 123 permissionRequestError

**Ajustes → Permissões.** Risco de pedir tudo de uma vez. Dar destaque a “Acesso no Android”, mostrar “Microfone • Permitido” e “Notificações • Negado” antes de “Abrir ajustes do sistema”. Em “Alteração não aplicada”, oferecer “Voltar” sem repetir a operação.

[Principal](imagens/09-27.png) · [Alternativa](imagens/09-27-b.png)