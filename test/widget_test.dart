import 'dart:convert';

import 'package:emsi_connect/main.dart';
import 'package:emsi_connect/screens/settings_page.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> signIn(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'etudiant@emsi.ma');
  await tester.enterText(find.byType(TextFormField).at(1), 'motdepasse');
  await tester.tap(find.text('Se connecter'));
  await tester.pumpAndSettle();
}

Future<void> openDrawer(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Open navigation menu'));
  await tester.pumpAndSettle();
}

class _TestAuthStorage extends GotrueAsyncStorage {
  const _TestAuthStorage();

  @override
  Future<String?> getItem({required String key}) async => null;

  @override
  Future<void> removeItem({required String key}) async {}

  @override
  Future<void> setItem({required String key, required String value}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    String encode(Map<String, Object> value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final header = encode({'alg': 'HS256', 'typ': 'JWT'});
    final payload = encode({
      'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
    });

    await Supabase.initialize(
      url: 'https://emsi.test',
      publishableKey: 'test-key',
      authOptions: const FlutterAuthClientOptions(
        pkceAsyncStorage: _TestAuthStorage(),
        autoRefreshToken: false,
        detectSessionInUri: false,
        persistSession: false,
      ),
      httpClient: MockClient((request) async {
        if (request.url.path == '/auth/v1/logout') {
          return http.Response('', 204);
        }
        expect(request.url.path, '/auth/v1/token');
        final credentials = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'access_token': '$header.$payload.c2ln',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'test-refresh-token',
            'user': {
              'id': '00000000-0000-4000-8000-000000000001',
              'email': credentials['email'],
              'app_metadata': {'provider': 'email'},
              'user_metadata': {'full_name': 'Sara El Amrani'},
              'aud': 'authenticated',
              'created_at': '2026-01-01T00:00:00Z',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  });
  setUp(() async {
    await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
  });
  tearDownAll(() => Supabase.instance.dispose());

  testWidgets('Email mal formé, mot de passe court et visibilité', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    final fields = find.byType(TextFormField);
    final password = find.byType(EditableText).at(1);
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
    await tester.tap(find.byIcon(Icons.visibility));
    await tester.pump();
    expect(tester.widget<EditableText>(password).obscureText, isFalse);
    await tester.tap(find.byIcon(Icons.visibility_off));
    await tester.pump();
    expect(tester.widget<EditableText>(password).obscureText, isTrue);

    await tester.enterText(fields.at(0), '@');
    await tester.enterText(fields.at(1), 'court');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('Email invalide'), findsOneWidget);
    expect(find.text('Au moins 8 caractères'), findsOneWidget);
    expect(find.text('Connexion'), findsOneWidget);
  });

  testWidgets('Grille sur fenêtre large et cours sur fenêtre étroite', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await signIn(tester);
    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);

    tester.view.physicalSize = const Size(360, 540);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mes cours'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Gestion de projet'),
      100,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('Gestion de projet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Connexion, cours, profil et déconnexion', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('Email obligatoire'), findsOneWidget);
    expect(find.text('Mot de passe obligatoire'), findsOneWidget);

    await signIn(tester);
    expect(find.text('Bienvenue sur EMSI Connect'), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.byType(GridView))).canPop(),
      isFalse,
    );

    await tester.tap(find.text('Mes cours'));
    await tester.pumpAndSettle();
    expect(find.text('Modules du semestre'), findsOneWidget);
    await tester.tap(find.text('Développement Multi-Plateforme'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final profileTile = find.text('Mon profil');
    await tester.ensureVisible(profileTile);
    await tester.tap(profileTile);
    await tester.pumpAndSettle();
    final detailsButton = find.text('Voir les détails');
    await tester.ensureVisible(detailsButton);
    await tester.tap(detailsButton);
    await tester.pumpAndSettle();
    expect(find.text('Sara El Amrani'), findsOneWidget);
    expect(find.text('Informatique'), findsOneWidget);
    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Nom : Sara El Amrani'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openDrawer(tester);
    expect(find.byType(UserAccountsDrawerHeader), findsOneWidget);
    await tester.tap(find.text('Déconnexion'));
    await tester.pumpAndSettle();
    expect(find.text('Connexion'), findsOneWidget);
    expect(Navigator.of(tester.element(find.byType(Form))).canPop(), isFalse);
  });

  testWidgets('Drawer, préférences locales et accès aux médias', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await signIn(tester);
    await openDrawer(tester);
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    final confirm = find.text('Afficher une confirmation');
    await tester.tap(find.text('Notifications'));
    await tester.tap(find.text('Mode compact'));
    await tester.tap(find.text('Afficher les informations complémentaires'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications : Désactivées'), findsOneWidget);
    expect(find.text('Mode compact : Activé'), findsOneWidget);
    expect(
      find.textContaining('Ces préférences sont conservées'),
      findsOneWidget,
    );
    final card = tester.widget<Card>(find.byType(Card));
    expect((card.child! as Padding).padding, const EdgeInsets.all(8));
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('Paramètres modifiés localement'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openDrawer(tester);
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Mode compact : Désactivé'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openDrawer(tester);
    await tester.tap(find.text('À propos'));
    await tester.pumpAndSettle();
    expect(find.text('Version pédagogique 1.0.0'), findsOneWidget);
    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();

    await openDrawer(tester);
    await tester.tap(find.text('Espace multimédia'));
    await tester.pumpAndSettle();
    expect(find.text('Prendre une photo'), findsOneWidget);
    expect(find.text('Galerie'), findsOneWidget);
    expect(find.text('Enregistrer'), findsOneWidget);
    if (kIsWeb) {
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enregistrement à tester sur Android/iOS.'),
        findsOneWidget,
      );
    }
  });

  testWidgets('Inscription accessible sur une fenêtre étroite', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 540);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();
    expect(find.text('Inscription'), findsOneWidget);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Sara');
    await tester.enterText(fields.at(1), 'sara@emsi.ma');
    await tester.enterText(fields.at(2), 'motdepasse');
    await tester.enterText(fields.at(3), 'different');
    final submit = find.text('Créer mon compte');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Les mots de passe ne correspondent pas'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await signIn(tester);
    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 2);
    expect(tester.takeException(), isNull);
  });
}
