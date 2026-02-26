"""
Patch v3: 
1. Add relative time parsing to parseAbsoluteTimeMs (+1m, +5m, +1h, +1d)
2. Remove 'enabled' from CronToolSchema (defaults to true in normalization)
"""
import sys, re

# ── Fix 1: Patch parseAbsoluteTimeMs to handle relative times ──
PARSE_FILE = r"C:\Users\Raúl\AppData\Roaming\npm\node_modules\openclaw\dist\parse-Ct1L1t7A.js"

with open(PARSE_FILE, "r", encoding="utf-8") as f:
    parse_content = f.read()

print(f"parse-Ct1L1t7A.js size: {len(parse_content)}")

OLD_PARSE = '''function parseAbsoluteTimeMs(input) {
\tconst raw = input.trim();
\tif (!raw) return null;
\tif (/^\\d+$/.test(raw)) {
\t\tconst n = Number(raw);
\t\tif (Number.isFinite(n) && n > 0) return Math.floor(n);
\t}
\tconst parsed = Date.parse(normalizeUtcIso(raw));
\treturn Number.isFinite(parsed) ? parsed : null;
}'''

NEW_PARSE = '''function parseAbsoluteTimeMs(input) {
\tconst raw = input.trim();
\tif (!raw) return null;
\tconst relMatch = raw.match(/^\\+([0-9]+)(s|m|h|d)$/i);
\tif (relMatch) {
\t\tconst n = parseInt(relMatch[1], 10);
\t\tconst u = relMatch[2].toLowerCase();
\t\tconst ms = u === "s" ? n*1000 : u === "m" ? n*60000 : u === "h" ? n*3600000 : n*86400000;
\t\treturn Date.now() + ms;
\t}
\tif (/^\\d+$/.test(raw)) {
\t\tconst n = Number(raw);
\t\tif (Number.isFinite(n) && n > 0) return Math.floor(n);
\t}
\tconst parsed = Date.parse(normalizeUtcIso(raw));
\treturn Number.isFinite(parsed) ? parsed : null;
}'''

idx = parse_content.find('function parseAbsoluteTimeMs(input)')
if idx == -1:
    print("ERROR: parseAbsoluteTimeMs not found!")
    sys.exit(1)

print(f"parseAbsoluteTimeMs found at index {idx}")

if parse_content.find(OLD_PARSE) == -1:
    # Try with spaces instead of tabs
    OLD_PARSE_SPACES = OLD_PARSE.replace('\t', '        ')
    NEW_PARSE_SPACES = NEW_PARSE.replace('\t', '        ')
    if parse_content.find(OLD_PARSE_SPACES) == -1:
        # Extract actual content for debugging
        snippet = parse_content[idx:idx+400]
        print(f"DEBUG: Actual content:\n{repr(snippet)}")
        print("ERROR: Could not match parseAbsoluteTimeMs function text!")
        sys.exit(1)
    else:
        parse_content = parse_content.replace(OLD_PARSE_SPACES, NEW_PARSE_SPACES, 1)
        print("Replaced (spaces indent)")
else:
    parse_content = parse_content.replace(OLD_PARSE, NEW_PARSE, 1)
    print("Replaced (tab indent)")

with open(PARSE_FILE, "w", encoding="utf-8") as f:
    f.write(parse_content)

print(f"New parse file size: {len(parse_content)}")

# Verify
with open(PARSE_FILE, "r", encoding="utf-8") as f:
    verify = f.read()
if 'relMatch' in verify:
    print("VERIFIED: relative time parsing added!")
else:
    print("ERROR: verification failed!")
    sys.exit(1)

# ── Fix 2: Remove 'enabled' from CronToolSchema ──
REPLY_FILE = r"C:\Users\Raúl\AppData\Roaming\npm\node_modules\openclaw\dist\reply-DRsqbakU.js"

with open(REPLY_FILE, "r", encoding="utf-8") as f:
    reply_content = f.read()

print(f"\nreply-DRsqbakU.js size: {len(reply_content)}")

# Find and remove the enabled field from CronToolSchema
# It should be right after deleteAfterRun
old_enabled = 'enabled: Type.Optional(Type.Boolean()),\n'
idx_enabled = reply_content.find(old_enabled)

if idx_enabled == -1:
    # Try with different whitespace
    old_enabled = 'enabled: Type.Optional(Type.Boolean()),'
    idx_enabled = reply_content.find(old_enabled)

if idx_enabled == -1:
    print("WARNING: 'enabled' field not found in CronToolSchema (may already be removed)")
else:
    # Make sure we're removing from CronToolSchema, not elsewhere
    # Find CronToolSchema position
    schema_start = reply_content.find('CronToolSchema = Type.Object')
    schema_region = reply_content[schema_start:schema_start+2000]
    
    # Find 'enabled' within the schema region
    enabled_in_schema = schema_region.find('enabled: Type.Optional(Type.Boolean())')
    
    if enabled_in_schema >= 0:
        abs_idx = schema_start + enabled_in_schema
        # Get surrounding context
        before = reply_content[abs_idx-100:abs_idx]
        after_text = reply_content[abs_idx:abs_idx+200]
        print(f"Found 'enabled' in CronToolSchema at absolute index {abs_idx}")
        
        # Remove the enabled line (with the trailing comma and whitespace)
        # Find the exact substring including surrounding newlines
        line_start = reply_content.rfind('\n', 0, abs_idx)
        if line_start == -1:
            line_start = reply_content.rfind(' ', abs_idx-60, abs_idx)
        
        # Find end of this property definition
        line_end = reply_content.find('\n', abs_idx)
        if line_end == -1:
            line_end = abs_idx + len('enabled: Type.Optional(Type.Boolean()),')
        
        # Extract what we're removing  
        to_remove = reply_content[abs_idx:abs_idx + len('enabled: Type.Optional(Type.Boolean()),')]
        print(f"Removing: {repr(to_remove)}")
        
        # Do a targeted replacement within the schema region
        # Replace 'enabled: Type.Optional(Type.Boolean()),\n' or similar
        # Use the exact text from deleteAfterRun to enabled to gatewayUrl as context
        
        # Simpler: find exact line and remove it
        # The line is typically: "        enabled: Type.Optional(Type.Boolean()),"
        # followed by whitespace and the next field
        
        # Let's find the precise text
        search_start = abs_idx - 5  # Some whitespace before
        search_snippet = reply_content[search_start:abs_idx + 60]
        print(f"Context: {repr(search_snippet)}")
        
        # Remove the enabled property entirely  
        # Find start of whitespace before 'enabled'
        i = abs_idx - 1
        while i >= 0 and reply_content[i] in ' \t':
            i -= 1
        ws_start = i + 1
        
        # Find end of property (after comma and any whitespace before next property)
        prop_end = abs_idx + len('enabled: Type.Optional(Type.Boolean()),')
        # Skip trailing whitespace/newline
        while prop_end < len(reply_content) and reply_content[prop_end] in ' \t\n\r':
            prop_end += 1
        
        removed_text = reply_content[ws_start:prop_end]
        print(f"Full removal: {repr(removed_text)}")
        
        reply_content = reply_content[:ws_start] + '\n\t' + reply_content[prop_end:]
        print("Removed 'enabled' from CronToolSchema")
    else:
        print("WARNING: 'enabled' not in CronToolSchema region")

with open(REPLY_FILE, "w", encoding="utf-8") as f:
    f.write(reply_content)

print(f"New reply file size: {len(reply_content)}")

# Final verification
with open(REPLY_FILE, "r", encoding="utf-8") as f:
    final = f.read()

schema_start = final.find('CronToolSchema = Type.Object')
schema_snippet = final[schema_start:schema_start+1600]
print(f"\n=== CronToolSchema (current) ===")
print(schema_snippet[:1200])

# Check parse file
with open(PARSE_FILE, "r", encoding="utf-8") as f:
    parse_final = f.read()
print(f"\n=== parse-Ct1L1t7A.js (current) ===")
print(parse_final)

print("\n=== SUMMARY ===")
print("1. parseAbsoluteTimeMs: relative time (+1m, +5m, +1h, +1d) support ADDED")
print("2. CronToolSchema: 'enabled' field REMOVED (defaults to true in normalization)")
