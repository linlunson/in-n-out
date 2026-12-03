package core

import (
	"os"
	"path/filepath"
	"testing"

	"github.com/metacubex/mihomo/constant"
)

// Repro for the 2026-10-22 phone failure: rules[0] references the injected
// Tailscale outbound but the core says "proxy [Tailscale] not found".
func TestTailscaleOutboundApplies(t *testing.T) {
	dir := t.TempDir()
	constant.SetHomeDir(dir)
	yaml := `mixed-port: 17890
proxies:
  - name: "Tailscale"
    type: "tailscale"
    state-dir: "` + filepath.Join(dir, "tsstate") + `"
    udp: true
rules:
  - "IP-CIDR,100.64.0.0/10,Tailscale,no-resolve"
`
	if err := os.WriteFile(filepath.Join(dir, "config.yaml"), []byte(yaml), 0o644); err != nil {
		t.Fatal(err)
	}
	cfg, err := loadSetupConfig(defaultSetupParams())
	if err != nil {
		t.Fatalf("loadSetupConfig: %v", err)
	}
	if _, ok := cfg.Proxies["Tailscale"]; !ok {
		t.Errorf("Tailscale outbound missing, proxies=%d", len(cfg.Proxies))
	}
	t.Logf("proxies=%d rules=%d", len(cfg.Proxies), len(cfg.Rules))
}
