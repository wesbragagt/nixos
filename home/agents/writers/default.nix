{
  easy-writer = {
    description = "Bounded mechanical edits and localized fixes.";
    color = "green";
    claudeModel = "haiku";
    ompModel = "ccflare/gpt-6-luna";
    instructions = (builtins.fromTOML (builtins.readFile ../../codex/agents/easy-writer.toml)).developer_instructions;
  };
  moderate-writer = {
    description = "Familiar multi-step implementation, diagnosis and refactoring.";
    color = "yellow";
    claudeModel = "sonnet";
    ompModel = "ccflare/gpt-6.1-terra";
    instructions = (builtins.fromTOML (builtins.readFile ../../codex/agents/moderate-writer.toml)).developer_instructions;
  };
  hard-writer = {
    description = "Interacting invariants, concurrency, architecture and partial failures.";
    color = "red";
    claudeModel = "opus";
    ompModel = "ccflare/gpt-6.2-sol";
    instructions = (builtins.fromTOML (builtins.readFile ../../codex/agents/hard-writer.toml)).developer_instructions;
  };
}
