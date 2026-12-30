import os
import unittest
import yaml


def load_docs(path):
    with open(path, "r", encoding="utf-8") as f:
        return [d for d in yaml.safe_load_all(f) if d]


class TestVaultAgentManifests(unittest.TestCase):
    def test_core_files_exist(self):
        required = [
            "README.md",
            "Makefile",
            ".github/workflows/ci.yml",
            "config/production.env.example",
            "serviceaccount.yaml",
            "vault-agent-configmap.yaml",
            "vault-agent-config.hcl",
            "template-database.ctmpl",
            "vault-agent-sidecar-pod.yaml",
            "vault-injector-deployment.yaml",
            "vault/policy.hcl",
            "vault/db-setup.sh",
        ]
        for path in required:
            self.assertTrue(os.path.exists(path), f"{path} must be present")

    def test_all_yaml_parses(self):
        for name in os.listdir("."):
            if name.endswith((".yaml", ".yml")):
                docs = load_docs(name)
                self.assertGreater(len(docs), 0, name)

    def test_configmap_and_sidecar_wired(self):
        cm = load_docs("vault-agent-configmap.yaml")[0]
        self.assertEqual(cm["kind"], "ConfigMap")
        self.assertEqual(cm["metadata"]["name"], "vault-agent-config")
        self.assertIn("vault-agent-config.hcl", cm["data"])
        self.assertIn("template-database.ctmpl", cm["data"])

        dep = load_docs("vault-agent-sidecar-pod.yaml")[0]
        volumes = dep["spec"]["template"]["spec"]["volumes"]
        cm_names = {v["configMap"]["name"] for v in volumes if "configMap" in v}
        self.assertIn("vault-agent-config", cm_names)

        sa_docs = load_docs("serviceaccount.yaml")
        sa_names = {d["metadata"]["name"] for d in sa_docs if d["kind"] == "ServiceAccount"}
        self.assertIn(dep["spec"]["template"]["spec"]["serviceAccountName"], sa_names)

    def test_vault_policy_defines_readonly_path(self):
        with open("vault/policy.hcl", "r", encoding="utf-8") as f:
            policy = f.read()
        self.assertIn('path "database/creds/readonly"', policy)
        self.assertIn('"read"', policy)


if __name__ == "__main__":
    unittest.main()
