import 'package:blink_android/core/theme.dart';
import 'package:blink_android/widgets/blink_full_drawer.dart';
import 'package:blink_android/widgets/compact_home_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a,Color b) {
  final x=a.computeLuminance(),y=b.computeLuminance();
  return x>y?(x+.05)/(y+.05):(y+.05)/(x+.05);
}
void main() {
  for(final theme in [blinkTheme(),blinkDarkTheme()]) {
    testWidgets('drawer labels have readable contrast in ${theme.brightness}',(tester)async{
      await tester.pumpWidget(MaterialApp(theme:theme,home:const Scaffold(body:BlinkFullDrawer())));
      final finder=find.text('Home');
      expect(find.text('Public Moments'),findsNothing);
      expect(find.text('Space & Explore'),findsNothing);
      expect(find.text('Blink Exchange'),findsNothing);
      expect(find.text('Check-Ins'),findsNothing);
      expect(finder,findsOneWidget);
      final text=tester.widget<Text>(finder);
      final material=tester.widget<Material>(find.ancestor(of:finder,matching:find.byType(Material)).first);
      expect(contrast(text.style!.color!,material.color!),greaterThanOrEqualTo(4.5));
      expect(tester.takeException(),isNull);
    });
    for(final width in [280.0,390.0]) {
      testWidgets('compact home keeps actions and all check-ins visible ${theme.brightness} $width',(tester)async{
        tester.view.physicalSize=Size(width,700);
        tester.view.devicePixelRatio=1;
        addTearDown((){tester.view.resetPhysicalSize();tester.view.resetDevicePixelRatio();});
        int? selected;
        String? tapped;
        await tester.pumpWidget(MaterialApp(theme:theme,home:Scaffold(body:SingleChildScrollView(
          child:BlinkCompactHomeHeader(showCheckins:true,viewerId:'me',mine:false,loading:false,
            checkins:const [
              {'userId':'me','user':{'name':'My name'},'status':'Working','emoji':'💻','note':'Today is busy'},
              {'userId':'other','user':{'name':'Another friend'},'status':'Enjoying the day','emoji':'😊','note':'A real update'},
            ],
            onCreate:(){},onReels:(){},onCreateCheckin:(){},onRefresh:(){},
            onFeedChanged:(i)=>selected=i,onCheckin:(value)=>tapped=value['userId'].toString()),
        ))));
        expect(find.text('Your world, right now.'),findsNothing);
        expect(find.text('Today is busy'),findsOneWidget);
        expect(find.text('A real update'),findsOneWidget);
        expect(find.byKey(const ValueKey('blink-home-quick-actions')), findsNothing);
        await tester.tap(find.text('A real update'));
        expect(tapped,'other');
        expect(find.text('Write note'),findsNothing);
        expect(find.text('Create Check-in'),findsOneWidget);
        expect(find.byKey(const ValueKey('blink-home-checkin-strip')),findsOneWidget);
        await tester.ensureVisible(find.text('My Moments'));
        await tester.tap(find.text('My Moments'));
        expect(selected,1);
        expect(tester.takeException(),isNull);
      });
    }
  }
}
