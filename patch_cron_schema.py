"""Patch CronToolSchema in reply-DRsqbakU.js to add explicit properties."""
import re

FILE = r"C:\Users\Raúl\AppData\Roaming\npm\node_modules\openclaw\dist\reply-DRsqbakU.js"

with open(FILE, "r", encoding="utf-8") as f:
    content = f.read()

# Find the old schema
old_start = "CronToolSchema = Type.Object({\n"
idx = content.find(old_start)
if idx == -1:
    print("ERROR: CronToolSchema not found")
    exit(1)

print(f"Found CronToolSchema at index {idx}")

# Find the matching closing paren+semicolon
# We need to find the end of Type.Object({...})
# Count braces from the opening {
depth = 0
schema_start = idx
i = idx + len("CronToolSchema = Type.Object(")
found_first = False
for j in range(i, len(content)):
    c = content[j]
    if c == '{':
        depth += 1
        found_first = True
    elif c == '}':
        depth -= 1
        if found_first and depth == 0:
            # Found the closing } of the object
            # Now find the closing ) of Type.Object(...)
            rest = content[j+1:j+5]
            if rest.startswith(')'):
                schema_end = j + 2  # include })
            else:
                schema_end = j + 1  # just }
            break

old_schema = content[schema_start:schema_end]
print(f"Old schema length: {len(old_schema)}")
print(f"Old schema:\n{old_schema}")

# Build new schema with explicit properties
new_schema = """CronToolSchema = Type.Object({
\taction: stringEnum(CRON_ACTIONS),
\tname: Type.Optional(Type.String({ description: "Job name" })),
\tschedule: Type.Optional(Type.Object({}, { additionalProperties: true, description: "Schedule object: {kind:'at',at:'+1m'} or {kind:'every',everyMs:60000} or {kind:'cron',expr:'...'}" })),
\tsessionTarget: Type.Optional(Type.String({ description: "main or isolated" })),
\twakeMode: Type.Optional(Type.String({ description: "now or next-heartbeat" })),
\tpayload: Type.Optional(Type.Object({}, { additionalProperties: true, description: "Payload: {kind:'systemEvent',text:'...'} or {kind:'agentTurn',text:'...'}" })),
\tdeleteAfterRun: Type.Optional(Type.Boolean({ description: "true for one-shot reminder" })),
\tenabled: Type.Optional(Type.Boolean()),
\tgatewayUrl: Type.Optional(Type.String()),
\tgatewayToken: Type.Optional(Type.String()),
\ttimeoutMs: Type.Optional(Type.Number()),
\tincludeDisabled: Type.Optional(Type.Boolean()),
\tjob: Type.Optional(Type.Object({}, { additionalProperties: true })),
\tjobId: Type.Optional(Type.String()),
\tid: Type.Optional(Type.String()),
\tpatch: Type.Optional(Type.Object({}, { additionalProperties: true })),
\ttext: Type.Optional(Type.String()),
\tmode: optionalStringEnum(CRON_WAKE_MODES),
\trunMode: optionalStringEnum(CRON_RUN_MODES),
\tcontextMessages: Type.Optional(Type.Number({
\t\tminimum: 0,
\t\tmaximum: REMINDER_CONTEXT_MESSAGES_MAX
\t}))
})"""

content = content[:schema_start] + new_schema + content[schema_end:]

with open(FILE, "w", encoding="utf-8") as f:
    f.write(content)

print(f"\nNew schema length: {len(new_schema)}")
print("SUCCESS: CronToolSchema patched")

# Verify
with open(FILE, "r", encoding="utf-8") as f:
    verify = f.read()

check_idx = verify.find("CronToolSchema = Type.Object({")
if check_idx >= 0:
    snippet = verify[check_idx:check_idx+500]
    print(f"\nVerification - first 500 chars of new schema:")
    print(snippet)
else:
    print("ERROR: verification failed")
