package core

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/metacubex/mihomo/constant"
)

// The phone regression of 2026-10-23, now explained: the subscription path
// runs without a script, so the Core merges the raw profile file as a base.
// mergeProfileBase replaces the `proxies` section with the base's copy, which
// drops the virtual Tailscale outbound the Dart side appended to the overlay,
// while the Tailscale-targeting rules survive -> "proxy [Tailscale] not found"
// and the whole subscription falls back to the built-in default.
func TestBaseMergeKeepsInjectedTailscaleOutbound(t *testing.T) {
	dir := t.TempDir()
	constant.SetHomeDir(dir)

	baseFile := filepath.Join(dir, "profile.yaml")
	baseYaml := `mixed-port: 7890
proxies:
  - name: "node-a"
    type: ss
    server: 1.2.3.4
    port: 8388
    cipher: aes-256-gcm
    password: p
proxy-groups:
  - name: "default"
    type: select
    proxies: ["node-a"]
rules:
  - "IP-CIDR,100.64.0.0/10,Tailscale,no-resolve"
  - "MATCH,node-a"
`
	if err := os.WriteFile(baseFile, []byte(baseYaml), 0o644); err != nil {
		t.Fatal(err)
	}

	// What the Dart overlay carries today: the subscription sections plus the
	// injected Tailscale outbound and its prepended rules.
	overlay := `mixed-port: 7890
proxies:
  - name: "node-a"
    type: ss
    server: 1.2.3.4
    port: 8388
    cipher: aes-256-gcm
    password: p
  - name: "Tailscale"
    type: tailscale
    state-dir: "` + filepath.Join(dir, "ts") + `"
proxy-groups:
  - name: "default"
    type: select
    proxies: ["node-a"]
rules:
  - "IP-CIDR,100.64.0.0/10,Tailscale,no-resolve"
  - "MATCH,node-a"
`
	cfg, err := loadConfigWithBase(&SetupBase{Path: baseFile, Overlay: overlay}, filepath.Join(dir, "config.yaml"))
	if err != nil {
		t.Fatalf("loadConfigWithBase = %v", err)
	}
	if _, ok := cfg.Proxies["Tailscale"]; !ok {
		names := []string{}
		for n := range cfg.Proxies {
			names = append(names, n)
		}
		t.Errorf("injected Tailscale outbound lost in base merge, proxies=%v", names)
	}
	t.Logf("proxies=%d rules=%d", len(cfg.Proxies), len(cfg.Rules))
	_ = strings.TrimSpace
}

// With Tailscale off the overlay has no injected outbound, but a pre-0.9
// profile file may still embed the auto-injected rules in its base. Those
// orphans must not reject the whole subscription.
func TestBaseMergeDropsOrphanTailscaleRules(t *testing.T) {
	dir := t.TempDir()
	constant.SetHomeDir(dir)

	baseFile := filepath.Join(dir, "profile.yaml")
	baseYaml := `mixed-port: 7890
proxies:
  - name: "node-a"
    type: ss
    server: 1.2.3.4
    port: 8388
    cipher: aes-256-gcm
    password: p
proxy-groups:
  - name: "default"
    type: select
    proxies: ["node-a"]
rules:
  - "IP-CIDR,100.64.0.0/10,Tailscale,no-resolve"
  - "MATCH,node-a"
`
	if err := os.WriteFile(baseFile, []byte(baseYaml), 0o644); err != nil {
		t.Fatal(err)
	}

	overlay := `mixed-port: 7890
proxies:
  - name: "node-a"
    type: ss
    server: 1.2.3.4
    port: 8388
    cipher: aes-256-gcm
    password: p
proxy-groups:
  - name: "default"
    type: select
    proxies: ["node-a"]
rules:
  - "MATCH,node-a"
`
	cfg, err := loadConfigWithBase(&SetupBase{Path: baseFile, Overlay: overlay}, filepath.Join(dir, "config.yaml"))
	if err != nil {
		t.Fatalf("loadConfigWithBase = %v", err)
	}
	t.Logf("proxies=%d rules=%d", len(cfg.Proxies), len(cfg.Rules))
}
