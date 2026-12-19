import { sshRun } from "../../lib/ssh.js";

export async function getHostAgeRecipient(target: string): Promise<string> {
  await sshRun(
    target,
    `sudo mkdir -p /var/lib/sops-nix && (sudo grep -qs AGE-SECRET-KEY-PQ /var/lib/sops-nix/key.txt || nix-shell -p age --run 'age-keygen -pq 2>/dev/null' | sudo tee -a /var/lib/sops-nix/key.txt >/dev/null) && sudo chmod 600 /var/lib/sops-nix/key.txt`,
  );

  const recipient = await sshRun(
    target,
    `sudo cat /var/lib/sops-nix/key.txt | nix-shell -p age --run 'age-keygen -y' 2>/dev/null | grep age1pq`,
  );

  if (!recipient) throw new Error("Failed to retrieve host age recipient from remote");
  return recipient;
}
