import QtQuick
import QtTest
import "../../../I18nCore.js" as Core
import "../../../lucidclock/ClockMath.js" as CM

TestCase {
    name: "ClockTranslation"
    QtObject {
        id: language
        readonly property var locale: Qt.locale("tr_TR")
        function tr(text, ...args) {
            return Core.tr({"Today":"Bugün", "Tomorrow":"Yarın", "Every day":"Her gün", "Weekdays":"Hafta içi", "Weekends":"Hafta sonu", "Every %1":"Her %1", "%1 s":"%1 sn", "%1 min":"%1 dk", "%1 h":"%1 sa", "%1 h %2 min":"%1 sa %2 dk", "in less than a minute":"bir dakikadan kısa bir süre içinde"}, text, args);
        }
        function trc(context, text, ...args) { return Core.trc({"time|in %1":"%1 sonra"}, context, text, args); }
    }
    QtObject {
        id: timerLanguage
        property var locale: Qt.locale("tr_TR")
        function tr(text, ...args) {
            return Core.tr(locale.name.indexOf("de") === 0
                ? {"%1 s timer":"%1-s-Timer", "%1 min timer":"%1-min-Timer", "%1 h timer":"%1-h-Timer"}
                : {"%1 s timer":"%1 sn zamanlayıcı", "%1 min timer":"%1 dk zamanlayıcı", "%1 h timer":"%1 sa zamanlayıcı"}, text, args);
        }
    }
    function test_generated_timer_names_follow_language_without_changing_storage() {
        const legacy = {label:"5 min timer"};
        timerLanguage.locale = Qt.locale("tr_TR");
        compare(CM.timerLabel(legacy,timerLanguage), "5 dk zamanlayıcı");
        compare(CM.timerLabel({label:"15 s timer",autoLabel:true},timerLanguage), "15 sn zamanlayıcı");
        compare(CM.timerLabel({label:"1.5 h timer",autoLabel:true},timerLanguage), "1,5 sa zamanlayıcı");
        timerLanguage.locale = Qt.locale("de_DE");
        compare(CM.timerLabel(legacy,timerLanguage), "5-min-Timer");
        compare(legacy.label, "5 min timer");
    }
    function test_custom_timer_names_are_preserved_even_when_matching_a_default() {
        compare(CM.timerLabel({label:"5 min timer",autoLabel:false},timerLanguage), "5 min timer");
        compare(CM.timerLabel({label:"Tea"},timerLanguage), "Tea");
        compare(CM.timerLabel(null,timerLanguage), "");
    }
    function test_repeat_days_use_selected_language() {
        compare(CM.daysText([1,2,3,4,5], true, language), "Hafta içi");
        compare(CM.daysText([0,6], true, language), "Hafta sonu");
        compare(CM.daysText([2], true, language), "Her Salı");
    }
    function test_relative_day_is_translated() {
        const now = new Date(2026,11,12,12).getTime();
        compare(CM.dayLabel(now,now,language), "Bugün");
        compare(CM.dayLabel(now+86400000,now,language), "Yarın");
        compare(CM.dayLabel(now+2*86400000,now,language), "Pazartesi");
    }
    function test_duration_and_alarm_hint_are_translated() {
        compare(CM.span(8000,language), "8 sn");
        compare(CM.span(5*60000,language), "5 dk");
        compare(CM.span(75*60000,language), "1 sa 15 dk");
        compare(CM.untilText(75*60000,language), "1 sa 15 dk sonra");
        compare(CM.untilText(15000,language), "bir dakikadan kısa bir süre içinde");
    }
    function test_twelve_hour_clock_uses_locale_period() {
        compare(CM.time(9,5,false,language), "9:05 ÖÖ");
        compare(CM.time(15,5,false,language), "3:05 ÖS");
    }
    function test_default_formatters_preserve_existing_callers() {
        compare(CM.time(9,5,false), "9:05 AM");
        compare(CM.span(75*60000), "1 h 15 min");
    }
}
