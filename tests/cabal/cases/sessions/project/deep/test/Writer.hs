-- quiet: yes
-- run: mkdir -p "$1/Made"
-- run: echo "module Made.First where" > "$1/Made/First.hs"
-- run: echo Made.First
main = return ()
