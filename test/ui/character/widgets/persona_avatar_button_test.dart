import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_chat.dart';
import 'package:memex/ui/character/view_models/persona_avatar_viewmodel.dart';
import 'package:memex/ui/character/widgets/persona_avatar_button.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets('loads the companion after the first frame', (tester) async {
    final character = CharacterModel(
      id: 'friend',
      name: '小安',
      tags: const [],
      persona: '温柔的朋友',
      enabled: true,
    );
    final router = _FakeMemexRouter(PersonaAvatarSummary(
      character: character,
      unreadCount: 1,
    ));
    final viewModel = PersonaAvatarViewModel(router: router);
    addTearDown(viewModel.dispose);

    expect(router.loadCount, 0);
    expect(viewModel.character, isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PersonaAvatarButton(
            viewModel: viewModel,
            onTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    expect(router.loadCount, 1);
    expect(find.byType(CharacterAvatar), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('renders an empty slot when no companion is available',
      (tester) async {
    final viewModel = PersonaAvatarViewModel(
      router: _FakeMemexRouter(const PersonaAvatarSummary(
        character: null,
        unreadCount: 0,
      )),
    );
    await viewModel.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PersonaAvatarButton(
            viewModel: viewModel,
            onTap: (_) {},
          ),
        ),
      ),
    );

    expect(find.byType(CharacterAvatar), findsNothing);
  });

  testWidgets('renders unread count and delegates taps', (tester) async {
    final character = CharacterModel(
      id: 'friend',
      name: '小安',
      tags: const [],
      persona: '温柔的朋友',
      enabled: true,
    );
    final viewModel = PersonaAvatarViewModel(
      router: _FakeMemexRouter(PersonaAvatarSummary(
        character: character,
        unreadCount: 3,
      )),
    );
    await viewModel.refresh();
    CharacterModel? tapped;
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PersonaAvatarButton(
            viewModel: viewModel,
            onTap: (value) => tapped = value,
          ),
        ),
      ),
    );

    expect(find.byType(CharacterAvatar), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.byType(PersonaAvatarButton));
    expect(tapped?.id, 'friend');
    expect(find.bySemanticsLabel(RegExp('^Chat')), findsOneWidget);
    expect(tester.getSize(find.byType(PersonaAvatarButton)),
        const Size.square(48));
    handle.dispose();
  });

  testWidgets(
      'uses AMOLED contrast tokens without BoxShadow on companion avatar and unread badge',
      (tester) async {
    final character = CharacterModel(
      id: 'friend',
      name: 'Clara',
      tags: const [],
      persona: 'Companion',
      enabled: true,
    );
    final viewModel = PersonaAvatarViewModel(
      router: _FakeMemexRouter(PersonaAvatarSummary(
        character: character,
        unreadCount: 5,
      )),
    );
    addTearDown(viewModel.dispose);
    await viewModel.refresh();

    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PersonaAvatarButton(
            viewModel: viewModel,
            onTap: (_) {},
          ),
        ),
      ),
    );

    final forumIcon = tester.widget<Icon>(find.byIcon(Icons.forum_rounded));
    expect(forumIcon.color, AppColors.onPrimary);

    final avatarFrameContainer = tester.widget<Container>(
      find
          .ancestor(
            of: find.byIcon(Icons.forum_rounded),
            matching: find.byType(Container),
          )
          .first,
    );
    final avatarDecoration = avatarFrameContainer.decoration as BoxDecoration;
    expect(avatarDecoration.color, AppColors.primary);
    expect(avatarDecoration.boxShadow, isNull);

    final badgeText = tester.widget<Text>(find.text('5'));
    expect(badgeText.style?.color, AppColors.onPrimary);

    final badgeContainer = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('5'),
            matching: find.byType(Container),
          )
          .first,
    );
    final badgeDecoration = badgeContainer.decoration as BoxDecoration;
    expect(badgeDecoration.color, AppColors.danger);
  });
}

class _FakeMemexRouter implements MemexRouter {
  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  _FakeMemexRouter(this.summary);

  final PersonaAvatarSummary summary;
  int loadCount = 0;

  @override
  Future<Result<PersonaAvatarSummary>> loadPersonaAvatarSummary() async {
    loadCount += 1;
    return Ok(summary);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
