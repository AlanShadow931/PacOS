# SPDX-License-Identifier: GPL-3.0-or-later
# Sourced by install.sh and uninstall.sh. KDE's qdbus is called qdbus6 on Arch
# and KDE neon and qdbus-qt6 on Fedora, and may not be installed at all; then
# gdbus (GLib) makes the same calls. Usage as qdbus6: SERVICE PATH MEMBER [ARGS].
if ! command -v qdbus6 >/dev/null; then
    if command -v qdbus-qt6 >/dev/null; then
        qdbus6() { qdbus-qt6 "$@"; }
    else
        qdbus6() {
            local service=$1 path=$2 member=$3 out arg args=()
            shift 3
            # Every argument PacOS passes is a string; quote it as GVariant
            # text so gdbus does not try to parse scripts as values.
            for arg in "$@"; do
                arg=${arg//\\/\\\\}
                args+=("'${arg//\'/\\\'}'")
            done
            if ! out=$(gdbus call --session --dest "$service" --object-path "$path" \
                    --method "$member" -- "${args[@]}" 2>/dev/null); then
                # Not a method: read it as a property (INTERFACE.NAME).
                out=$(gdbus call --session --dest "$service" --object-path "$path" \
                    --method org.freedesktop.DBus.Properties.Get \
                    "${member%.*}" "${member##*.}") || return 1
            fi
            # "(<'value'>,)", "(true,)" or "()" -> value
            out=${out#(}; out=${out%)}; out=${out%,}
            out=${out#<}; out=${out%>}
            if [[ $out == \'*\' ]]; then out=${out:1:-1}
            elif [[ $out == \"*\" ]]; then out=${out:1:-1}; fi
            [[ -n $out ]] && printf '%s\n' "$out"
            return 0
        }
    fi
fi
