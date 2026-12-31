import 'package:flutter_test/flutter_test.dart';
import 'package:gudvib/core/widgets/status_animation.dart';
import 'package:gudvib/core/widgets/status_style.dart';
import 'package:gudvib/core/widgets/story_strip.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump.dart';

const _banner = 'Mode démo : contenu fictif, rien n’est envoyé';

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

Future<void> _enter(WidgetTester tester) async {
  await tester.tap(find.text('Continuer avec Google'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, 'alexdemo');
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Continuer'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a normal build shows no fictitious content', (tester) async {
    await pumpApp(tester);
    expect(find.text(_banner), findsNothing);
    expect(find.text('Marie Dérilus'), findsNothing);
  });

  testWidgets('searches, opens a chat and adds a typed message', (
    tester,
  ) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    await _enter(tester);
    expect(find.text(_banner), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'david');
    await tester.pumpAndSettle();
    expect(find.text('Marie Dérilus'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Marie Dérilus'));
    await tester.pumpAndSettle();
    expect(find.text(_banner), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Bonsoir');
    await tester.pump();
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    expect(find.text('Bonsoir'), findsOneWidget);
  });

  testWidgets('every tab and menu screen lays out on a phone', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    await _enter(tester);
    for (final tab in ['Espaces', 'Statuts', 'Appels', 'Discussions']) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    for (final entry in ['Mon profil', 'À propos de GudVib']) {
      await tester.tap(find.byTooltip('Ouvrir le menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, entry));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: entry);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('every settings rubric opens a real page', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    await _enter(tester);
    await tester.tap(find.byTooltip('Ouvrir le menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Paramètres'));
    await tester.pumpAndSettle();
    for (final rubric in ['Notifications', 'Stockage']) {
      await tester.tap(find.text(rubric));
      await tester.pumpAndSettle();
      expect(find.textContaining('404'), findsNothing, reason: rubric);
      expect(tester.takeException(), isNull, reason: rubric);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the new message button opens the contacts', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    await _enter(tester);
    await tester.tap(find.byTooltip('Nouveau message'));
    await tester.pumpAndSettle();
    expect(find.text('Vos contacts'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '@jeanb');
    await tester.pumpAndSettle();
    expect(find.text('David Pierre'), findsNothing);
    await tester.tap(find.text('Jean Baptiste'));
    await tester.pumpAndSettle();
    expect(find.text('Salut ! Comment ça va ?'), findsNothing);
    expect(find.byTooltip('Message vocal'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Nouveau message'), findsOneWidget);
  });

  testWidgets('stories head both conversations and groups', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    await _enter(tester);
    expect(find.byType(StoryStrip).hitTestable(), findsOneWidget);
    await tester.tap(find.text('Espaces').last);
    await tester.pumpAndSettle();
    expect(find.byType(StoryStrip).hitTestable(), findsOneWidget);
  });

  testWidgets('a status can be liked; download needs the owner’s consent', (
    tester,
  ) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    await _enter(tester);
    await tester.tap(find.text('Statuts').last);
    await tester.pumpAndSettle();

    // The viewer moves on its own: advance by hand.
    Future<void> open(String ago) async {
      await tester.tap(find.text(ago));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    await open('il y a 45 min');
    expect(find.byTooltip('Télécharger'), findsOneWidget);
    expect(find.byTooltip('Repartager'), findsOneWidget);
    await tester.tap(find.byTooltip('J’aime'));
    await tester.pump();
    expect(find.byTooltip('Je n’aime plus'), findsOneWidget);
    expect(find.text('Week-end à la mer'), findsOneWidget);

    // Two screens of Marie, then on to Jean, whose status cannot be saved.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Grosse journée, mais on tient 💪'), findsOneWidget);
    expect(find.byTooltip('Télécharger'), findsNothing);

    // A swipe goes back to the previous contact.
    await tester.drag(find.byType(PageView), const Offset(350, 0));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Week-end à la mer'), findsOneWidget);

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsNothing);
  });

  testWidgets('a meeting is joined, controlled and left', (tester) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    await _enter(tester);
    await tester.tap(find.text('Appels').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mode réunion'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rejoindre').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Couper le micro'));
    await tester.pump();
    await tester.tap(find.text('Participer'));
    await tester.pumpAndSettle();
    // The choice made before entering is kept.
    expect(find.byTooltip('Activer le micro'), findsOneWidget);
    await tester.tap(find.byTooltip('Lever la main'));
    await tester.pump();
    expect(find.text('✋ Vous avez levé la main'), findsOneWidget);
    await tester.tap(find.byTooltip('Plus d’options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sous-titres'));
    await tester.pumpAndSettle();
    expect(find.textContaining('programme de samedi'), findsOneWidget);
    await tester.tap(find.byTooltip('Quitter'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle réunion'), findsOneWidget);
  });

  testWidgets('a text status takes a background, a font and an effect', (
    tester,
  ) async {
    _phone(tester);
    await pumpApp(tester, demo: true);
    await _enter(tester);
    await tester.tap(find.text('Statuts').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Nouveau statut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Texte'));
    await tester.pumpAndSettle();

    expect(statusColors, hasLength(15));
    expect(statusGradients, hasLength(26));
    // Five free fonts and ten Premium ones; ten free movements and thirty
    // Premium ones, besides none.
    expect(statusFonts, hasLength(15));
    expect(freeFonts, 5);
    expect(TextMotion.values.where((m) => m.premium), hasLength(30));
    expect(TextMotion.values.where((m) => !m.premium), hasLength(11));
    expect(TextEffect.values, hasLength(11));
    expect(inkOn([const Color(0xFFFFFFFF)]), Colors.black);

    await tester.enterText(find.byType(TextField).last, 'Bonne journée');
    await tester.tap(find.byTooltip('Police'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lobster'));
    await tester.tap(find.byTooltip('Effet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Néon'));
    await tester.pumpAndSettle();
    final shown = tester.widget<StyledStatusText>(
      find.byType(StyledStatusText),
    );
    expect(shown.text, 'Bonne journée');
    expect(shown.font, 'Lobster');
    expect(shown.effect, TextEffect.neon);

    // Every effect draws.
    for (final effect in TextEffect.values) {
      await tester.ensureVisible(find.text(effect.label));
      await tester.tap(find.text(effect.label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: effect.name);
    }

    // A free status publishes; a Premium movement is refused.
    await tester.tap(find.byTooltip('Publier'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Statut publié'), findsOneWidget);
    // The notice lies over the tools until it leaves.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Animé'));
    await tester.pumpAndSettle();
    for (final motion in TextMotion.values) {
      await tester.ensureVisible(find.text(motion.label));
      await tester.tap(find.text(motion.label));
      // Movements repeat: pumpAndSettle would never return.
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 550));
        expect(tester.takeException(), isNull, reason: motion.name);
      }
    }
    await tester.tap(find.byTooltip('Publier'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Réservé au Premium'), findsOneWidget);
  });
}
