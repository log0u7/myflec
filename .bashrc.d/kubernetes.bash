# ~/.bashrc.d/kubernetes.bash
# kubectl, helm and kustomize: completion, short aliases, and context and
# namespace switching (kctx, kns)
# https://kubernetes.io/docs/reference/kubectl/quick-reference/

if _myflec_has kubectl; then
    _myflec_completion kubectl completion bash

    # k: kubectl, completed like kubectl (kubectl Quick Reference)
    alias k='kubectl'
    if declare -F __start_kubectl >/dev/null; then
        complete -o default -F __start_kubectl k
    fi

    # The oh-my-zsh kubectl plugin names
    alias kg='kubectl get'
    alias kd='kubectl describe'
    alias kaf='kubectl apply -f'
    alias kapk='kubectl apply -k'
    alias kdel='kubectl delete'
    alias kl='kubectl logs'
    alias klf='kubectl logs -f'
    alias keti='kubectl exec -t -i'
    alias kpf='kubectl port-forward'
    alias kgp='kubectl get pods'
    alias kgd='kubectl get deployment'
    alias kgs='kubectl get svc'
    alias kge='kubectl get events --sort-by=.lastTimestamp'

    # Contexts and namespaces: kubectx and kubens when installed, else the
    # same names on kubectl config. kctx lists the contexts (* marks the
    # current one), kctx <context> switches; kns prints the namespace of
    # the current context, kns <namespace> changes it.
    if _myflec_has kubectx; then
        alias kctx='kubectx'
    else
        kctx() {
            if [ -n "${1:-}" ]; then
                kubectl config use-context "$1"
            else
                kubectl config get-contexts
            fi
        }
    fi
    if _myflec_has kubens; then
        alias kns='kubens'
    else
        kns() {
            local _ns
            if [ -n "${1:-}" ]; then
                kubectl config set-context --current --namespace "$1"
            else
                _ns="$(kubectl config view --minify -o 'jsonpath={..namespace}')" || return
                echo "${_ns:-default}"
            fi
        }
    fi

    # Tab completes context and namespace names, aliases included. The word
    # is read up to the cursor, colons included (EKS contexts are ARNs):
    # bash replaces only what follows the last colon.
    _myflec_kube_words() {
        local _cur="${COMP_LINE:0:COMP_POINT}"
        _cur="${_cur##*[[:space:]]}"
        mapfile -t COMPREPLY < <(compgen -W "$1" -- "$_cur")
        if [[ "$_cur" == *:* && "$COMP_WORDBREAKS" == *:* ]]; then
            COMPREPLY=("${COMPREPLY[@]#"${_cur%:*}:"}")
        fi
    }
    _myflec_kctx_complete() {
        _myflec_kube_words "$(kubectl config get-contexts -o name 2>/dev/null)"
    }
    _myflec_kns_complete() {
        _myflec_kube_words "$(kubectl get namespaces -o 'jsonpath={.items[*].metadata.name}' 2>/dev/null)"
    }
    complete -F _myflec_kctx_complete kctx
    complete -F _myflec_kns_complete kns
fi

if _myflec_has helm; then
    _myflec_completion helm completion bash
    # The oh-my-zsh helm plugin names, but its h: most people's history
    alias hin='helm install'
    alias hup='helm upgrade'
    alias hun='helm uninstall'
fi

if _myflec_has kustomize; then
    _myflec_completion kustomize completion bash
fi
