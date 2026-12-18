"""Regression tests for static AHK module dependency checks."""
import tempfile
import unittest
from pathlib import Path

from scripts.check_architecture import check


class ModuleDependenciesTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name).resolve()
        (self.root / "Lib").mkdir()
        self.write("Rabbit.ahk", "#Include <RabbitCaller>\n")
        self.write("Lib/RabbitCaller.ahk", "")
        self.write("Lib/RabbitOwner.ahk", "RabbitWork(\n    value := 0\n) {\n}\n")

    def write(self, name, source):
        (self.root / name).write_text(source, encoding="utf-8")

    def test_top_level_call_requires_a_direct_include(self):
        self.write("Lib/RabbitBridge.ahk", "#Include RabbitOwner.ahk\n")
        self.write("Lib/RabbitCaller.ahk", "#Include RabbitBridge.ahk\nrabbitwork()\n")
        _, errors = check(self.root)
        self.assertEqual(errors, ["Lib/RabbitCaller.ahk: include Lib/RabbitOwner.ahk directly for RabbitWork"])

    def test_settings_entry_is_checked_separately_from_resident_includes(self):
        self.write("RabbitSettings.ahk", "#Include <RabbitSettingsWindow>\nRabbitWork()\n")
        self.write("Lib/RabbitSettingsWindow.ahk", "#Include RabbitOwner.ahk\n")
        _, errors = check(self.root)
        self.assertEqual(errors, ["RabbitSettings.ahk: include Lib/RabbitOwner.ahk directly for RabbitWork"])
        self.write("RabbitSettings.ahk", "#Include <RabbitSettingsWindow>\n")
        self.write("Lib/RabbitCaller.ahk", "#Include RabbitSettingsWindow.ahk\n")
        _, errors = check(self.root)
        self.assertEqual(errors, ["Rabbit.ahk: keep Lib/RabbitSettingsWindow.ahk in the on-demand settings process"])

    def test_comments_strings_and_member_names_are_not_dependencies(self):
        self.write("Lib/RabbitCaller.ahk", '/*\n#Include Missing.ahk\n*/\nobj.RabbitWork("RabbitWork") ; RabbitWork\n')
        _, errors = check(self.root)
        self.assertEqual(errors, [])

    def test_cycle_through_an_alternative_relative_path(self):
        self.write("Lib/RabbitOwner.ahk", "#Include RabbitCaller.ahk\n")
        self.write("Lib/RabbitCaller.ahk", "#Include ../Lib/RabbitOwner.ahk\n")
        _, errors = check(self.root)
        self.assertEqual(len(errors), 1)
        self.assertIn("Include cycle:", errors[0])

    def test_unprefixed_root_module_cannot_hide_an_include_cycle(self):
        self.write("Lib/RabbitCaller.ahk", "#Include Other.ahk\n")
        self.write("Lib/Other.ahk", "#Include RabbitCaller.ahk\n")
        _, errors = check(self.root)
        self.assertIn("Lib/Other.ahk: first-party module names must start with Rabbit", errors)
        self.assertTrue(any("Include cycle:" in error and "Lib/Other.ahk" in error for error in errors))

    def test_generated_resources_and_submodule_internals_stay_outside_the_graph(self):
        (self.root / "Lib" / "RimeDepot").mkdir()
        self.write("Lib/RabbitCaller.ahk", "#Include RimeDepot/Dependency.ahk\n")
        self.write("Lib/RimeDepot/Dependency.ahk", "#Include MissingUpstream.ahk\n")
        self.write("Lib/RabbitCompiledResources.ahk", "#Include MissingGeneratedInput.ahk\n")
        edges, errors = check(self.root)
        self.assertEqual(errors, [])
        self.assertEqual(edges["Lib/RabbitCaller.ahk"], {"Lib/RimeDepot/Dependency.ahk"})
        self.assertNotIn("Lib/RimeDepot/Dependency.ahk", edges)
        self.assertNotIn("Lib/RabbitCompiledResources.ahk", edges)

    def test_duplicate_owner_and_missing_file_are_both_reported(self):
        self.write("Lib/RabbitCaller.ahk", "#Include Missing.ahk\nrabbitwork() {\n}\n")
        _, errors = check(self.root)
        self.assertEqual(len(errors), 2)
        self.assertTrue(any("defined in both" in error for error in errors))
        self.assertTrue(any("missing include Missing.ahk" in error for error in errors))

    def test_settings_page_rejects_window_and_sibling_dependencies(self):
        self.write("Lib/RabbitSettingsWindow.ahk", "class RabbitSettingsWindow {\n}\n")
        self.write("Lib/RabbitOtherSettingsPage.ahk", "class RabbitOtherSettingsPage {\n}\n")
        self.write(
            "Lib/RabbitExampleSettingsPage.ahk",
            "#Include ../Lib/RabbitSettingsWindow.ahk\n#Include <RabbitOtherSettingsPage>\n"
            "class RabbitExampleSettingsPage {\n    other := RabbitOtherSettingsPage()\n}\n",
        )
        _, errors = check(self.root)
        self.assertEqual(len(errors), 2)
        self.assertTrue(any("rabbitsettingswindow" in error.lower() for error in errors))
        self.assertTrue(any("rabbitothersettingspage" in error.lower() for error in errors))

    def test_settings_page_rejects_owner_access_to_pages_and_their_controls(self):
        self.write("Lib/RabbitBehaviorSettingsPage.ahk", "this.show_tips := this.owner.AddCheckbox()\n")
        self.write(
            "Lib/RabbitExampleSettingsPage.ahk",
            "this.owner.SWITCHER_PAGE.Load()\nowner.appearance_font.Value := 1\nthis.owner.show_tips.Value := 1\n"
            "owner.model_pages[1].EnsureSettings()\n",
        )
        _, errors = check(self.root)
        self.assertEqual(len(errors), 4)
        for field in ("switcher_page", "appearance_font", "show_tips", "model_pages"):
            self.assertTrue(any(field in error.lower() for error in errors), errors)

    def test_settings_tab_obeys_page_boundaries_and_owns_its_controls(self):
        self.write("Lib/RabbitRimeDepotSettingsTab.ahk", """
this.url_edit := this.owner.AddEdit()
this.owner.MODEL_PAGES[2].Load()
RabbitRimeDepotSettings.Save(api, values)
""")
        self.write("Lib/RabbitSwitcherSettingsPage.ahk", """
#Include RabbitRimeDepotSettingsTab.ahk
owner.url_edit.Value := "example"
""")
        _, errors = check(self.root)
        self.assertEqual(len(errors), 4, errors)
        for violation in (
            "owner.MODEL_PAGES", "RabbitRimeDepotSettings.Save",
            "depend on rabbitrimedepotsettingstab", "owner.url_edit",
        ):
            self.assertTrue(any(violation in error for error in errors), errors)

    def test_settings_page_rejects_model_construction_storage_and_deployment(self):
        for call in (
            "RabbitBehaviorSettingsModel(api)", "UIStyleSettings(api)", "RimeLeversApi(api)",
            "api.save_settings(data)", "rime.config_open(id)", "RabbitRimeDepotSettings.Save(api, values)",
            "RegWrite(value)", "this.workflow.Deploy(plan)", "RabbitLaunchDeployerWorker(operation)",
        ):
            with self.subTest(call=call):
                self.write("Lib/RabbitExampleSettingsPage.ahk", "    value := " + call + "\n")
                _, errors = check(self.root)
                self.assertEqual(len(errors), 1, errors)
                self.assertIn("RabbitExampleSettingsPage.ahk", errors[0])

    def test_legacy_single_page_apply_cannot_return(self):
        self.write("Lib/RabbitSettingsWindow.ahk", "    ApplyCurrentPage() {\n    }\nthis.ApplyBehaviorSettings()\n")
        self.write("Lib/RabbitExampleSettingsPage.ahk", "    applySettings() => true\n")
        _, errors = check(self.root)
        self.assertEqual(len(errors), 3)
        self.assertTrue(all("ApplyAllPendingSettings" in error for error in errors))

    def test_model_page_base_can_be_extended_but_must_obey_page_boundaries(self):
        self.write(
            "Lib/RabbitExampleSettingsPage.ahk",
            "#Include RabbitModelSettingsPage.ahk\n"
            "class RabbitExampleSettingsPage extends RabbitModelSettingsPage {\n}\n",
        )
        self.write(
            "Lib/RabbitModelSettingsPage.ahk",
            "class RabbitModelSettingsPage {\n    other := owner.depot_page\n}\n",
        )
        _, errors = check(self.root)
        self.assertEqual(len(errors), 1)
        self.assertIn("Lib/RabbitModelSettingsPage.ahk:", errors[0])
        self.assertIn("depot_page", errors[0])

    def test_settings_page_uses_owner_coordination_and_workflow_models(self):
        self.write("Lib/RabbitSettingsWindow.ahk", "    ApplyAllPendingSettings() {\n    }\n")
        self.write("Lib/RabbitRimeDepotSettingsTab.ahk", """
this.owner.workflow.SaveRimeDepotSettings(values)
this.owner.SetRimeDepotStatus("owner.model_pages[1]") ; owner.model_pages
""")
        self.write("Lib/RabbitExampleSettingsPage.ahk", """
class RabbitExampleSettingsPage {
    Load(owner) {
        this.depot_tab.EnsureSettings()
        this.label := owner.AddText("owner.application_page")
        this.status := owner.AddText(owner.status)
        this.model := owner.workflow.CreateBehaviorSettingsModel()
        this.model.Save(this.draft)
        field := RabbitRimeDepotSettings.RPPI_URL_KEY
        this.owner.Deploy(plan)
        owner.UpdateWorkspace()
        owner.footer_status.Value := 'this.owner.behavior_tabs'
        owner.window_theme.Apply() ; this.ApplySettings()
        return owner.selected_page == 2
    }
}
/*
RabbitSettingsWindow()
this.rime.config_open(id)
*/
""")
        _, errors = check(self.root)
        self.assertEqual(errors, [])
