#!/usr/bin/env bats
# kubernetes.bash: cached completion for kubectl, helm and kustomize, the
# aliases, and kctx/kns, on kubectl config unless kubectx/kubens are there.

load helpers

setup() {
    sandbox_home
    mkdir -p "$TEST_SANDBOX/bin" "$TEST_SANDBOX/core"
    # PATH holds the stand-ins and the three commands the completion cache
    # runs: a kubectl or helm of the host (CI runners ship them) stays out
    local c
    for c in mkdir mv rm; do
        ln -s "$(type -P "$c")" "$TEST_SANDBOX/core/$c"
    done
    export REPO
}

teardown() {
    rm -rf "$TEST_SANDBOX"
}

# Source kubernetes.bash in a clean bash, then run $1
_in_module() {
    PATH="$TEST_SANDBOX/bin:$TEST_SANDBOX/core" "$BASH" --norc --noprofile -c '
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        . "$REPO/.bashrc.d/kubernetes.bash"
        '"$1" 2>&1
}

# kubectl stand-in: the calls the module makes, each one logged
fake_kubectl() {
    cat >"$TEST_SANDBOX/bin/kubectl" <<'SCRIPT'
#!/bin/sh
echo "$*" >>"$HOME/kubectl.calls"
case "$*" in
"completion bash")
    echo '__start_kubectl() { COMPREPLY=(stand-in); }'
    echo 'complete -o default -F __start_kubectl kubectl'
    ;;
"config get-contexts") printf '%s\n' 'CURRENT   NAME' '*         dev' '          prod' ;;
"config get-contexts -o name")
    printf '%s\n' dev arn:aws:eks:eu-west-1:000000000000:cluster/prod \
        arn:aws:eks:eu-west-1:000000000000:cluster/staging
    ;;
"config use-context "*) echo "Switched to context \"$3\"." ;;
"config view --minify -o jsonpath={..namespace}")
    [ -f "$HOME/ns" ] && IFS= read -r ns <"$HOME/ns"
    printf '%s' "${ns:-}"
    ;;
"config set-context --current --namespace "*) echo "$5" >"$HOME/ns" ;;
"get namespaces -o jsonpath={.items[*].metadata.name}") printf 'default kube-system team' ;;
*)
    echo "error: unknown command \"$1\" for \"kubectl\"" >&2
    exit 1
    ;;
esac
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/kubectl"
}

# helm or kustomize stand-in: `<tool> completion bash` only
fake_completer() {
    cat >"$TEST_SANDBOX/bin/$1" <<SCRIPT
#!/bin/sh
[ "\$*" = "completion bash" ] || { echo "Error: unknown command \"\$1\" for \"$1\"" >&2; exit 1; }
echo '__start_$1() { :; }'
echo 'complete -o default -F __start_$1 $1'
SCRIPT
    chmod +x "$TEST_SANDBOX/bin/$1"
}

# kubectx or kubens stand-in: never run while the module loads
fake_unrun() {
    printf '#!/bin/sh\necho "%s stand-in: not run while loading: $*" >&2\nexit 2\n' "$1" \
        >"$TEST_SANDBOX/bin/$1"
    chmod +x "$TEST_SANDBOX/bin/$1"
}

@test "kubernetes: without kubectl, helm and kustomize, it is silent and defines nothing" {
    run "$BASH" --norc --noprofile -c '
        PATH="$1"
        _myflec_has() { command -v "$1" >/dev/null 2>&1; }
        . "$REPO/.bashrc.d/_functions.bash"
        before="$(alias -p; complete -p; declare -F)"
        . "$REPO/.bashrc.d/kubernetes.bash"
        [ "$before" = "$(alias -p; complete -p; declare -F)" ] && echo unchanged
    ' _ "$TEST_SANDBOX/bin:$TEST_SANDBOX/core"
    [ "$output" = unchanged ]
}

@test "kubernetes: kubectl's completion is cached, and k completes like kubectl" {
    fake_kubectl
    _in_module 'true'
    run _in_module 'complete -p k; alias k kgp kaf kl keti kpf'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "complete -o default -F __start_kubectl k" ]
    [ "${lines[1]}" = "alias k='kubectl'" ]
    [ "${lines[2]}" = "alias kgp='kubectl get pods'" ]
    [ "${lines[3]}" = "alias kaf='kubectl apply -f'" ]
    [ "${lines[4]}" = "alias kl='kubectl logs'" ]
    [ "${lines[5]}" = "alias keti='kubectl exec -t -i'" ]
    [ "${lines[6]}" = "alias kpf='kubectl port-forward'" ]
    # two shells, one run of kubectl completion bash
    [ "$(cat "$HOME/kubectl.calls")" = "completion bash" ]
    [ -s "$XDG_CACHE_HOME/myflec/completions/kubectl.bash" ]
}

@test "kubernetes: without kubectx and kubens, kctx and kns go through kubectl config" {
    fake_kubectl
    run _in_module 'kctx; kctx prod; kns; kns team >/dev/null; kns'
    [ "$status" -eq 0 ]
    [ "${lines[1]}" = "*         dev" ]
    [ "${lines[3]}" = 'Switched to context "prod".' ]
    [ "${lines[4]}" = default ]
    [ "${lines[5]}" = team ]
}

@test "kubernetes: kctx completes context names, colons included, and kns namespaces" {
    fake_kubectl
    run _in_module '
        for COMP_LINE in "kctx d" "kctx arn:aws:eks:eu-west-1:000000000000:cluster/st" "kctx arn:"; do
            COMP_POINT=${#COMP_LINE}
            _myflec_kctx_complete
            echo "${COMPREPLY[*]}"
        done
        COMP_LINE="kns t" COMP_POINT=5
        _myflec_kns_complete
        echo "${COMPREPLY[*]}"
        complete -p kctx kns'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = dev ]
    [ "${lines[1]}" = cluster/staging ]
    [ "${lines[2]}" = "aws:eks:eu-west-1:000000000000:cluster/prod aws:eks:eu-west-1:000000000000:cluster/staging" ]
    [ "${lines[3]}" = team ]
    [ "${lines[4]}" = "complete -F _myflec_kctx_complete kctx" ]
    [ "${lines[5]}" = "complete -F _myflec_kns_complete kns" ]
}

@test "kubernetes: kubectx and kubens, when installed, back kctx and kns" {
    fake_kubectl
    fake_unrun kubectx
    fake_unrun kubens
    run _in_module 'alias kctx kns; declare -F kctx kns || echo "no functions"'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "alias kctx='kubectx'" ]
    [ "${lines[1]}" = "alias kns='kubens'" ]
    [ "${lines[2]}" = "no functions" ]
}

@test "kubernetes: helm and kustomize completions are cached, without kubectl" {
    fake_completer helm
    fake_completer kustomize
    run _in_module 'complete -p helm kustomize; alias hin hup hun; alias k 2>/dev/null || echo "no k"'
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "complete -o default -F __start_helm helm" ]
    [ "${lines[1]}" = "complete -o default -F __start_kustomize kustomize" ]
    [ "${lines[2]}" = "alias hin='helm install'" ]
    [ "${lines[3]}" = "alias hup='helm upgrade'" ]
    [ "${lines[4]}" = "alias hun='helm uninstall'" ]
    [ "${lines[5]}" = "no k" ]
    [ -s "$XDG_CACHE_HOME/myflec/completions/helm.bash" ]
    [ -s "$XDG_CACHE_HOME/myflec/completions/kustomize.bash" ]
}
