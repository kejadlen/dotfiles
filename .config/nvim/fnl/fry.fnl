;; Pickers that run fry in a Rex float.

(local runner (.. (os.getenv :HOME) "/.dotfiles/bin/,nvim-fry"))

;; The same keys as fzf.vim's default g:fzf_action.
(local open-commands {:enter :edit
                      :ctrl-t :tabedit
                      :ctrl-v :vsplit
                      :ctrl-x :split})

;; Each picker's on-accept, by the ID its float reports back with.
(local handlers [])

(fn notify-failure [result]
  (when (not= result.code 0)
    (vim.notify (.. "Couldn't open the picker: " result.stderr)
                vim.log.levels.ERROR)))

(fn pick [{: label : source : options : on-accept}]
  (table.insert handlers on-accept)
  (let [opener vim.env.REX_BLOCK
        ;; A float starts with Rex's bare PATH, which lacks fd, fry, and nvim.
        command [:/usr/bin/env (.. "PATH=" vim.env.PATH)
                 runner vim.v.servername opener (tostring (length handlers))
                 source (unpack options)]
        ;; Centered at 80% x 60%, the same box as the other Rex floats.
        request {:bounds [0.1 0.2 0.8 0.6]
                 :focus true
                 :layout {:block {:flavor :com.superlogical.terminal.shell
                                  : label
                                  :options {: command
                                            :cwd (vim.fn.getcwd)
                                            :shell :none}}}}]
    (vim.system [:rex :api :call :-s opener :session.new_layer
                 (vim.json.encode request)]
                {:text true} (vim.schedule_wrap notify-failure))))

;; ,nvim-fry calls this over RPC. Scheduled, so that a prompt such as the swap
;; file one doesn't leave the float waiting for an answer.
(fn accept [id key value]
  (vim.schedule #((. handlers id) key value))
  "")

(fn open-file [key path]
  (vim.cmd {:cmd (. open-commands key)
            :args [(vim.fn.fnamemodify path ":.")]
            :magic {:file false :bar false}}))

(fn files []
  (let [cwd (vim.fn.getcwd)]
    ;; Source, preview, and frecency match ,f, so the two share picks.
    (pick {:label :files
           :source "fd --type f --strip-cwd-prefix --hidden --follow --exclude .git"
           :options [:--frecency :cwd :--preview "bat -n --color=always {}"]
           :on-accept (fn [key path] (open-file key (.. cwd "/" path)))})))

{: files : accept}
