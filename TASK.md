## Current task

Release cc-statusline 0.1.2. Since 0.1.1 the bash subagent renderer is removed (the mod draws the agent panel rows), the plugin is MIT-licensed, lib/account-validation.sh moved into this repo (design §4.21; ../cc-switch commit 800c205 now sources it from here), and the README gives the plugin install line its own block. First action: run `just release patch`.