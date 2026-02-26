"""
Patch CronToolSchema v2: Replace empty schedule/payload objects with
proper inner schemas so the model generates kind, at, text, etc.
"""
import sys

FILE = r"C:\Users\Raúl\AppData\Roaming\npm\node_modules\openclaw\dist\reply-DRsqbakU.js"

# ── Schedule: replace empty object with inner properties ──
OLD_SCHEDULE = (
    'Type.Optional(Type.Object({}, '
    '{ additionalProperties: true, '
    "description: \"Schedule object: {kind:'at',at:'+1m'} "
    "or {kind:'every',everyMs:60000} or {kind:'cron',expr:'...'}\" }))"
)

NEW_SCHEDULE = (
    "Type.Optional(Type.Object({ "
    "kind: Type.String({ description: \"Schedule type: 'at' for one-time, 'every' for recurring, 'cron' for cron expression\" }), "
    "at: Type.Optional(Type.String({ description: \"For kind='at': relative time e.g. '+1m','+5m','+1h','+1d' or ISO date\" })), "
    "everyMs: Type.Optional(Type.Number({ minimum: 1, description: \"For kind='every': interval in milliseconds\" })), "
    "expr: Type.Optional(Type.String({ description: \"For kind='cron': cron expression e.g. '*/5 * * * *'\" })) "
    "}))"
)

# ── Payload: replace empty object with inner properties ──
OLD_PAYLOAD = (
    'Type.Optional(Type.Object({}, '
    '{ additionalProperties: true, '
    "description: \"Payload: {kind:'systemEvent',text:'...'} "
    "or {kind:'agentTurn',text:'...'}\" }))"
)

NEW_PAYLOAD = (
    "Type.Optional(Type.Object({ "
    "kind: Type.String({ description: \"Payload type: 'systemEvent' for text reminders\" }), "
    "text: Type.Optional(Type.String({ description: \"The reminder text (required for kind='systemEvent')\" })), "
    "message: Type.Optional(Type.String({ description: \"Agent turn message (required for kind='agentTurn')\" })) "
    "}))"
)

# ── Apply patches ──
with open(FILE, "r", encoding="utf-8") as f:
    content = f.read()

print(f"File size: {len(content)}")

# Verify old strings exist
idx_sched = content.find(OLD_SCHEDULE)
idx_payload = content.find(OLD_PAYLOAD)
print(f"Old schedule found at: {idx_sched}")
print(f"Old payload found at:  {idx_payload}")

if idx_sched == -1:
    print("ERROR: Old schedule text not found!")
    sys.exit(1)
if idx_payload == -1:
    print("ERROR: Old payload text not found!")
    sys.exit(1)

# Replace schedule first (appears before payload)
content = content.replace(OLD_SCHEDULE, NEW_SCHEDULE, 1)
print(f"Schedule replaced: {len(OLD_SCHEDULE)} -> {len(NEW_SCHEDULE)} chars")

# Replace payload
content = content.replace(OLD_PAYLOAD, NEW_PAYLOAD, 1)
print(f"Payload replaced:  {len(OLD_PAYLOAD)} -> {len(NEW_PAYLOAD)} chars")

with open(FILE, "w", encoding="utf-8") as f:
    f.write(content)

print(f"\nNew file size: {len(content)}")

# Verify
with open(FILE, "r", encoding="utf-8") as f:
    verify = f.read()

idx_new_sched = verify.find("kind: Type.String({ description: \"Schedule type:")
idx_new_payload = verify.find("kind: Type.String({ description: \"Payload type:")
print(f"\nVerification:")
print(f"  New schedule inner props at: {idx_new_sched}")
print(f"  New payload inner props at:  {idx_new_payload}")

if idx_new_sched > 0 and idx_new_payload > 0:
    # Show a snippet of the new schema
    schema_start = verify.find("CronToolSchema = Type.Object")
    snippet = verify[schema_start:schema_start+1600]
    print(f"\n=== New CronToolSchema (first 1600 chars) ===")
    print(snippet)
    print("\nSUCCESS: schedule and payload schemas patched with inner properties!")
else:
    print("ERROR: Verification failed!")
    sys.exit(1)
