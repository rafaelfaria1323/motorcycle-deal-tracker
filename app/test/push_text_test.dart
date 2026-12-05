import 'package:flutter_test/flutter_test.dart';
import 'package:motorcycle_deal_tracker/core/localization/app_language.dart';
import 'package:motorcycle_deal_tracker/core/platform/push.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/notification_kind.dart';
import 'package:motorcycle_deal_tracker/features/settings/domain/quiet_hours.dart';
import 'package:motorcycle_deal_tracker/features/settings/presentation/push_text.dart';

void main() {
  test('without a session there is nothing to switch', () {
    expect(
      pushSubtitle(PushState.off, signedIn: false),
      startsWith('Inicie sessão'),
    );
    expect(pushSwitchEnabled(PushState.off, signedIn: false), isFalse);
  });

  test('the iPhone outside the home-screen app is told how', () {
    expect(
      pushSubtitle(PushState.needsHomeScreen, signedIn: true),
      contains('Adicionar ao ecrã principal'),
    );
    expect(
      pushSwitchEnabled(PushState.needsHomeScreen, signedIn: true),
      isFalse,
    );
  });

  test('on and off can be switched; blocked ones point to the settings', () {
    expect(pushSwitchEnabled(PushState.on, signedIn: true), isTrue);
    expect(pushSwitchEnabled(PushState.off, signedIn: true), isTrue);
    expect(pushSwitchEnabled(PushState.denied, signedIn: true), isFalse);
    expect(
      pushSubtitle(PushState.denied, signedIn: true),
      contains('Definições › Notificações'),
    );
  });

  test('the Android app points to the browser', () {
    expect(
      pushSubtitle(PushState.nativeApp, signedIn: true),
      contains('abra a app no Chrome'),
    );
    expect(pushSwitchEnabled(PushState.nativeApp, signedIn: true), isFalse);
  });

  test("reads the browser's subscription", () {
    expect(
      parseSubscription(
        '{"endpoint":"https://web.push.apple.com/abc","expirationTime":null,'
        '"keys":{"p256dh":"BKey","auth":"Auth"}}',
      ),
      (
        endpoint: 'https://web.push.apple.com/abc',
        p256dh: 'BKey',
        auth: 'Auth',
      ),
    );
  });

  test('quiet hours say when alerts wait, in both languages', () {
    expect(
      quietHoursSubtitle(QuietHours.standard),
      startsWith('Das 23:00 às 08:00 (hora de Portugal)'),
    );
    expect(
      quietHoursSubtitle(
        const QuietHours(enabled: true, startHour: 0, endHour: 9),
        language: AppLanguage.english,
      ),
      startsWith('From 00:00 to 09:00 (Portugal time)'),
    );
    expect(
      quietHoursSubtitle(QuietHours.standard.copyWith(enabled: false)),
      startsWith('Desligadas'),
    );
    expect(quietHourText(8), '08:00');
    expect(quietHourText(23), '23:00');
  });

  group('notification types (N.207)', () {
    test('all on, one or two by name, or how many', () {
      expect(
        notificationTypesSubtitle(const {}, admin: false),
        'Todas ligadas',
      );
      expect(
        notificationTypesSubtitle(const {
          NotificationKind.priceIncrease,
        }, admin: false),
        'Desligadas: Subidas de preço',
      );
      expect(
        notificationTypesSubtitle(
          const {
            NotificationKind.priceIncrease,
            NotificationKind.weeklySummary,
          },
          admin: false,
          language: AppLanguage.english,
        ),
        'Off: Price rises and Weekly summary',
      );
      expect(
        notificationTypesSubtitle(const {
          NotificationKind.newListing,
          NotificationKind.recall,
          NotificationKind.visitReminder,
        }, admin: false),
        '3 desligadas',
      );
    });

    test("an admin's kinds count only for admins", () {
      const muted = {NotificationKind.runHealth};
      expect(notificationTypesSubtitle(muted, admin: false), 'Todas ligadas');
      expect(
        notificationTypesSubtitle(muted, admin: true),
        'Desligadas: Problemas na recolha de anúncios',
      );
      expect(
        NotificationKind.forAccount(admin: false),
        isNot(contains(NotificationKind.adminNotice)),
      );
      expect(NotificationKind.forAccount(admin: true), NotificationKind.values);
    });

    test('every kind has a name in both languages', () {
      for (final language in AppLanguage.values) {
        final names = {
          for (final kind in NotificationKind.values)
            notificationKindName(kind, language: language),
        };
        expect(names, hasLength(NotificationKind.values.length));
      }
    });
  });
}
