"""Offline tests for fixed bootstrap, collision handling and the Nix entry point."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("bootstrap", ROOT / "scripts/bootstrap-plugins.py")
bootstrap = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bootstrap)
FISH = shutil.which("fish")


class BootstrapTests(unittest.TestCase):
    @unittest.skipUnless(FISH, "fish required")
    def test_fisher_state_survives_restart_and_partial_failure_preserves_manifest(self):
        with tempfile.TemporaryDirectory(prefix="fisher state ") as temp:
            base = Path(temp)
            config = base / "config/fish"
            config.mkdir(parents=True)
            manifest = config / "fish_plugins"
            reviewed = "owner/plugin@" + "a" * 40 + "\n"
            manifest.write_text(reviewed)
            source = base / "fisher.fish"
            source.write_text('''function fisher
    if test -e "$FISH_TEST_MARKER"; and not set -q _fisher_plugins[1]
        return 1
    end
    if set -q FISH_TEST_PARTIAL
        set -eU _fisher_plugins
        printf '' > "$__fish_config_dir/fish_plugins"
        return 0
    end
    set -U _fisher_plugins (cat "$__fish_config_dir/fish_plugins")
    touch "$FISH_TEST_MARKER"
end
''')
            env = dict(HOME=str(base), XDG_CONFIG_HOME=str(base / "config"),
                       XDG_DATA_HOME=str(base / "data"), XDG_STATE_HOME=str(base / "state"),
                       XDG_CACHE_HOME=str(base / "cache"), FISH_TEST_MARKER=str(base / "installed"))
            with patch.dict(os.environ, env):
                bootstrap.restore_fisher(source, manifest)
                bootstrap.restore_fisher(source, manifest)
                self.assertIn("_fisher_plugins", (config / "fish_variables").read_text())
                with patch.dict(os.environ, FISH_TEST_PARTIAL="1"):
                    with self.assertRaises(subprocess.CalledProcessError):
                        bootstrap.restore_fisher(source, manifest)
            self.assertEqual(manifest.read_text(), reviewed)

    def test_current_manifests_are_complete_and_pinned(self):
        manager, lock = bootstrap.read_pins(ROOT)
        self.assertEqual(len(manager), 40)
        self.assertIn("lazy.nvim", lock)
        self.assertNotIn("denops.vim", lock)

    def test_unpinned_or_unmapped_plugins_fail_before_any_download(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "fish").mkdir()
            (root / "nvim/lua/plugins").mkdir(parents=True)
            (root / "fish/fish_plugins").write_text("jorgebucaran/fisher@" + "a" * 40 + "\n")
            (root / "nvim/lua/plugins/lazy-lock.json").write_text(json.dumps({"lazy.nvim": {"commit": "b" * 40}}))
            sources = root / "nvim/plugin-sources.json"
            sources.write_text("{}")
            with self.assertRaisesRegex(ValueError, "match every"):
                bootstrap.read_pins(root)
            sources.write_text('{"lazy.nvim":"folke/lazy.nvim"}')
            (root / "fish/fish_plugins").write_text("jorgebucaran/fisher@main\n")
            with self.assertRaisesRegex(ValueError, "Invalid Fisher"):
                bootstrap.read_pins(root)

    def test_collision_preflight_leaves_all_destinations_untouched(self):
        with tempfile.TemporaryDirectory() as temp:
            config = Path(temp)
            (config / "nvim").mkdir()
            sentinel = config / "nvim/init.lua"
            sentinel.write_text("keep")
            with self.assertRaisesRegex(ValueError, "Existing config"):
                bootstrap.config_links(ROOT, config, home=config.parent, platform="linux")
            self.assertFalse((config / "fish").exists())
            self.assertEqual(sentinel.read_text(), "keep")

    def test_all_legacy_links_are_replaced_and_platforms_are_separate(self):
        with tempfile.TemporaryDirectory() as temp:
            home = Path(temp)
            config = home / "custom-xdg"
            linux = bootstrap.config_links(ROOT, config, home=home, platform="linux")
            mac = bootstrap.config_links(ROOT, config, home=home, platform="darwin")
            self.assertEqual({target for _, target in linux},
                             {config / name for name in ["fish", "nvim", "herdr/config.toml", "git", "lazygit", "peco", "nix", "home-manager"]}
                             | {home / ".bashrc"})
            self.assertEqual({t for _, t in mac} - {t for _, t in linux},
                             {config / name for name in ["wezterm", "ghostty"]})
            bootstrap.apply_config_links(linux)
            for source, target in linux:
                self.assertEqual(target.resolve(), source.resolve())
            # Applying a second time must leave existing correct links alone.
            bootstrap.apply_config_links(bootstrap.config_links(ROOT, config, home=home, platform="linux"))

    def test_late_config_collision_does_not_partially_link_other_settings(self):
        with tempfile.TemporaryDirectory() as temp:
            home = Path(temp)
            config = home / ".config"
            (config / "git").mkdir(parents=True)
            with self.assertRaisesRegex(ValueError, "Existing config"):
                bootstrap.config_links(ROOT, config, home=home, platform="linux")
            self.assertFalse((config / "fish").exists())
            self.assertFalse((home / ".bashrc").exists())

    def test_checkout_uses_exact_commit_and_preserves_local_changes(self):
        with tempfile.TemporaryDirectory(prefix="pin checkout ") as temp:
            base = Path(temp)
            origin = base / "origin"
            bootstrap.run("git", "init", "--quiet", origin)
            def commit(content):
                (origin / "version").write_text(content)
                bootstrap.git(origin, "add", ".")
                bootstrap.git(origin, "-c", "user.name=Test", "-c", "user.email=test@example.invalid",
                              "commit", "--quiet", "-m", content)
                return bootstrap.git(origin, "rev-parse", "HEAD")
            first = commit("first")
            commit("latest")
            dest = base / "checkout"
            bootstrap.checkout_pin(dest, str(origin), first)
            self.assertEqual((dest / "version").read_text(), "first")
            bootstrap.checkout_pin(dest, str(origin), first)  # idempotent
            (dest / "version").write_text("local changes")
            with self.assertRaisesRegex(ValueError, "Local changes"):
                bootstrap.checkout_pin(dest, str(origin), first)
            self.assertEqual((dest / "version").read_text(), "local changes")


class SetupEntryTests(unittest.TestCase):
    @unittest.skipUnless(FISH, "fish required")
    def test_nix_profile_wins_over_legacy_paths(self):
        with tempfile.TemporaryDirectory(prefix="nix path ") as temp:
            base = Path(temp)
            binary = base / ".nix-profile/bin"
            binary.mkdir(parents=True)
            names = ["go", "python3", "fish", "herdr", "nvim"]
            for name in names:
                executable = binary / name
                executable.write_text("#!/bin/sh\nexit 0\n")
                executable.chmod(0o755)
            result = subprocess.run([FISH, "--no-config", "-c",
                                     'source "$argv[1]"; command -s go python3 fish herdr nvim',
                                     str(ROOT / "fish/config.fish")],
                                    env=dict(os.environ, HOME=str(base), XDG_CONFIG_HOME=str(base / ".config"),
                                             XDG_DATA_HOME=str(base / ".local/share")),
                                    capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.splitlines(), [str(binary / name) for name in names])

    def test_build_only_never_activates_or_updates_lock(self):
        with tempfile.TemporaryDirectory(prefix="nix entry ") as temp:
            base = Path(temp)
            binary = base / "bin"
            binary.mkdir()
            log = base / "calls"
            nix = binary / "nix"
            nix.write_text('''#!/usr/bin/env bash
printf '%s\\n' "$*" >> "$NIX_TEST_LOG"
if [[ $1 != build ]]; then exit 90; fi
for ((i=1; i<=$#; i++)); do
  if [[ ${!i} == --out-link ]]; then
    ((i+=1)); ln -s /nix/store/test-generation "${!i}"; break
  fi
done
''')
            nix.chmod(0o755)
            result = subprocess.run(["bash", str(ROOT / "scripts/setup-nix.sh"), "env2-mac", "--build-only"],
                                    env=dict(os.environ, PATH=str(binary) + os.pathsep + os.environ["PATH"],
                                             NIX_TEST_LOG=str(log)), capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            calls = log.read_text().splitlines()
            self.assertEqual(len(calls), 2)
            for call in calls:
                self.assertIn("--no-update-lock-file", call)
                self.assertIn("--no-write-lock-file", call)
            self.assertIn("#homeConfigurations.env2-mac.activationPackage", calls[0])
            self.assertIn("#darwinConfigurations.env2-mac.system", calls[1])

    def test_only_mac_switches_darwin_and_failure_stops_activation(self):
        with tempfile.TemporaryDirectory(prefix="nix apply ") as temp:
            base = Path(temp)
            log = base / "calls"
            (base / "activate").write_text('#!/bin/sh\necho activate >> "$NIX_TEST_LOG"\n')
            (base / "activate").chmod(0o755)
            nix = base / "nix"
            nix.write_text('''#!/usr/bin/env bash
printf '%s\\n' "$*" >> "$NIX_TEST_LOG"
case "$1:$*" in
    eval:*username) id -un ;;
    eval:*homeDirectory) echo "$HOME" ;;
    eval:*autoMigrate) echo true ;;
    build:*) ln -s "$HOME" "${!#}" ;;
    run:*) exit "$SWITCH_STATUS" ;;
    *) exit 90 ;;
esac
''')
            nix.chmod(0o755)
            env = dict(os.environ, HOME=temp, XDG_STATE_HOME=temp, NIX_TEST_LOG=str(log),
                       PATH=temp + os.pathsep + os.environ["PATH"])
            for host, status in [("env2-mac", 9), ("env1-mac", 0), ("env4-wsl", 0)]:
                with self.subTest(host=host):
                    log.write_text("")
                    result = subprocess.run(["bash", str(ROOT / "scripts/setup-nix.sh"), host, "--packages-only"],
                                            env=dict(env, SWITCH_STATUS=str(status)), capture_output=True, text=True)
                    self.assertEqual(result.returncode, status, result.stderr)
                    calls = log.read_text().splitlines()
                    if host.endswith("-mac"):
                        switch, = [call for call in calls if call.startswith("run ")]
                        self.assertIn("#darwin-rebuild -- switch --sudo --flake", switch)
                        self.assertIn(f"#{host} --no-write-lock-file --no-update-lock-file", switch)
                    else:
                        self.assertNotIn("darwin", log.read_text())
                    self.assertEqual("activate" in calls, status == 0)
                    state = base / "dotfiles/nix-host"
                    if status:
                        self.assertFalse(state.exists())
                    else:
                        self.assertEqual(state.read_text().strip(), host)

    @unittest.skipUnless(FISH, "fish required")
    def test_update_nix_remembers_host_and_propagates_failures(self):
        with tempfile.TemporaryDirectory(prefix="nix fish ") as temp:
            base = Path(temp)
            repo = base / "repo"
            source = repo / "fish/conf.d/custom/update-nix.fish"
            source.parent.mkdir(parents=True)
            shutil.copyfile(ROOT / "fish/conf.d/custom/update-nix.fish", source)
            scripts = repo / "scripts"
            scripts.mkdir()
            (scripts / "setup-nix.sh").write_text('printf "%s\\n" "$*"; exit 7\n')
            state = base / "state/dotfiles"
            state.mkdir(parents=True)
            (state / "nix-host").write_text("env4-wsl\n")
            env = dict(os.environ, XDG_STATE_HOME=str(base / "state"))
            result = subprocess.run([FISH, "--no-config", "-c", 'source "$argv[1]"; update-nix', str(source)],
                                    env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 7, result.stderr)
            self.assertIn("env4-wsl --packages-only", result.stdout)
            home_only = subprocess.run([FISH, "--no-config", "-c",
                                        'source "$argv[1]"; update-nix --home-only', str(source)],
                                       env=env, capture_output=True, text=True)
            self.assertEqual(home_only.returncode, 7)
            self.assertIn("env4-wsl --home-only", home_only.stdout)
            invalid = subprocess.run([FISH, "--no-config", "-c",
                                      'source "$argv[1]"; update-nix wrong-host', str(source)],
                                     env=env, capture_output=True, text=True)
            self.assertEqual(invalid.returncode, 2)


if __name__ == "__main__":
    unittest.main()
