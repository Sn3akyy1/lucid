import QtQuick
import QtTest
import "../../../I18nCore.js" as Core

TestCase {
    name: "I18nCore"

    function test_lookup_missing() {
        compare(Core.tr({}, "Battery", []), "Battery");
        compare(Core.tr({ "Battery": "" }, "Battery", []), "Battery");
        compare(Core.tr({ "Battery": "Batería" }, "Battery", []), "Batería");
    }

    function test_format_order() {
        compare(Core.tr({ "%1 of %2": "%2 de %1" }, "%1 of %2", [3, 5]), "5 de 3");
    }

    function test_format_percent() {
        compare(Core.format("100%", []), "100%");
        compare(Core.format("%1%", [40]), "40%");
        compare(Core.format("%1 and %2", [1]), "1 and %2");
    }

    function test_plural() {
        var s = { "%1 update": { "one": "%1 actualización", "other": "%1 actualizaciones" } };
        compare(Core.trn(s, "%1 update", "%1 updates", 1, []), "1 actualización");
        compare(Core.trn(s, "%1 update", "%1 updates", 0, []), "0 actualizaciones");
        compare(Core.trn(s, "%1 update", "%1 updates", 2, []), "2 actualizaciones");
        compare(Core.trn({}, "%1 update", "%1 updates", 2, []), "2 updates");
    }

    function test_plural_russian() {
        var s = { "%1 word": { "one": "%1 слово", "few": "%1 слова", "many": "%1 слов", "other": "%1 слов" } };
        compare(Core.trn(s, "%1 word", "%1 words", 1, []), "1 слово");
        compare(Core.trn(s, "%1 word", "%1 words", 21, []), "21 слово");
        compare(Core.trn(s, "%1 word", "%1 words", 3, []), "3 слова");
        compare(Core.trn(s, "%1 word", "%1 words", 12, []), "12 слов");
        compare(Core.trn(s, "%1 word", "%1 words", 112, []), "112 слов");
        compare(Core.trn(s, "%1 word", "%1 words", 114, []), "114 слов");
        compare(Core.trn(s, "%1 word", "%1 words", 5, []), "5 слов");
    }

    function test_context() {
        compare(Core.trc({ "verb|Open": "Abrir" }, "verb", "Open", []), "Abrir");
        compare(Core.trc({}, "verb", "Open", []), "Open");
    }

    function test_inherited_catalog_keys_are_not_translations() {
        compare(Core.lookup({}, "constructor"), undefined);
        compare(Core.lookup({}, "toString"), undefined);
    }

    function test_russian_fraction_uses_other_form() {
        compare(Core.pluralForm({few: "", other: ""}, 1.5), "other");
        compare(Core.pluralForm({few: "", other: ""}, 2.5), "other");
        compare(Core.pluralForm({few: "", other: ""}, 21), "one");
        compare(Core.trn({"%1 word": {one:"%1 слово", few:"%1 слова", many:"%1 слов", other:"%1 слова"}}, "%1 word", "%1 words", 1.5, []), "1.5 слова");
    }

    function test_language_tags_accept_both_separators() {
        compare(Core.resolve("auto", "tr-TR", ["tr"]), "tr");
        compare(Core.resolve("auto", "es_MX", ["es-MX", "es"]), "es-MX");
        compare(Core.resolve("de-de", "", ["de_DE"]), "de_DE");
    }

    function test_search_handles_turkish_case_and_accents() {
        compare(Core.searchKey("IŞIK"), Core.searchKey("ışık"));
        compare(Core.searchKey("İnternet"), Core.searchKey("internet"));
        compare(Core.searchKey("écran"), "ecran");
        compare(Core.searchKey(undefined), "");
    }

    function test_turkish_display_case_keeps_dotted_and_dotless_i() {
        compare(Core.lower("BİLDİRİMLER", "tr"), "bildirimler");
        compare(Core.lower("IŞIK", "tr_TR"), "ışık");
        compare(Core.upper("iletişim", "tr"), "İLETİŞİM");
        compare(Core.upper("light", "en"), "LIGHT");
    }

    function test_resolve_region() {
        compare(Core.resolve("auto", "es_MX", ["es"]), "es");
        compare(Core.resolve("auto", "es_MX", ["es", "es_MX"]), "es_MX");
        compare(Core.resolve("auto", "fr_FR", ["es"]), "en");
        compare(Core.resolve("en", "es_MX", ["es"]), "en");
        compare(Core.resolve("es", "", ["es"]), "es");
        compare(Core.resolve("de", "es_MX", ["es"]), "en");
    }

    function test_resolve_env() {
        compare(Core.envLocale("", "", "es_MX.UTF-8"), "es_MX");
        compare(Core.envLocale("C.UTF-8", "", "es_MX.UTF-8"), "");
        compare(Core.envLocale("", "de_DE.UTF-8@euro", "es_MX.UTF-8"), "de_DE");
        compare(Core.envLocale("", "", ""), "");
        compare(Core.envLocale("", "", "POSIX"), "");
    }

    function test_candidates() {
        compare(Core.candidates("es_MX"), ["es_MX", "es"]);
        compare(Core.candidates("es"), ["es"]);
        compare(Core.candidates(""), []);
    }
}
