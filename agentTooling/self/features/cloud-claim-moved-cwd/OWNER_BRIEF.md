A follow-up to the lifecycle-gaps orchestration (agentTooling #191, #192, #193). The owner asked, 2026-11-30, "What do we do about the costing issue", and answered "Ya" to fixing its cause in agentTooling rather than repairing the one record.

### 1. A cloud implementer whose working directory moved is claimed by no feature

humanNetworkMap's `pull-agenttooling-pr192` (humanNetworkMap#401) recorded build $0: its cloud implementer session cost about $3.74, but after a container restart its working directory was `/home/user` rather than the checkout, so neither the branch nor #192's pin claimed it, and the capture listed only $0.27 of it as unclaimed. Make such a session priced by its feature, and make the close say so when its own session is unclaimed.

## Scope

- **Owned:** 1.
- **Not owed:** none.
- **Process:** none.
