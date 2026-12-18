# The stream of Claude Code or Codex, one JSON line at a time, as agent-run.sh reads it. A line that is not JSON stands
# as {"said": ...}.
def base: tostring | split("/") | last;
def run: (if type == "array" then join(" ") else tostring end) as $c |
  if ($c | test("openspot[\"]? +guide")) then "Reading the guide"
  elif ($c | test("openspot[\"]? +check")) then "Checking the spot"
  elif ($c | test("openspot[\"]? +render")) then "Rendering the spot"
  elif ($c | test("openspot[\"]? +prompt")) then "Reading the spot"
  elif ($c | test("(^|[^A-Za-z0-9_-])swiftc? ")) then "Compiling the view"
  else "Running " + ($c | sub("^(/bin/)?(ba|z)?sh +-l?c +"; "") | sub("^[\"\u0027]+"; "") | split(" ")[0] | base | sub("[\"\u0027]+$"; "")) end;
def said: tostring | split("\n") | map(select(test("\\S"))) | first // empty | .[0:80];
def event: fromjson? // {said: .};

# The step that a line shows: what the agent does now, or the words it says.
def step: event |
if .said then empty
elif .type == "assistant" then .message.content[]? |
  if .type == "text" then .text | said
  elif .type != "tool_use" then empty
  elif .name == "Read" then "Reading " + (.input.file_path | base)
  elif .name == "Write" then "Writing " + (.input.file_path | base)
  elif .name == "Edit" or .name == "MultiEdit" then "Editing " + (.input.file_path | base)
  elif .name == "Glob" or .name == "Grep" then "Looking through files"
  elif .name == "Bash" then .input.command | run
  else empty end
elif .type == "item.started" and .item.type == "command_execution" then .item.command | run
elif .type == "item.completed" and .item.type == "file_change" then "Writing " + (.item.changes[0].path | base)
elif .type == "item.completed" and .item.type == "agent_message" then .item.text | said
else empty end;

# The words of a failure that a line holds: a line that is not JSON, or the error of a JSON line.
def failure: event |
if .said then .said
elif .type == "result" and .is_error then .result // .subtype
elif .type == "error" then .message
elif .type == "turn.failed" then .error.message
else empty end;
