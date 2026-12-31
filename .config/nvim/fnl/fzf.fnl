;; https://github.com/junegunn/fzf/blob/master/README-VIM.md

(local fry (require :fry))

(fn init-keymaps []
  (vim.keymap.set :n :<leader>b (if fry.available? fry.buffers ":Buffers<cr>")
                  {:noremap true})
  (vim.keymap.set :n :<leader>f (if fry.available? fry.files ":Files<cr>")
                  {:noremap true})
  (vim.keymap.set :n :<leader>t (if fry.available? fry.tags ":Tags<cr>")
                  {:noremap true})
  (vim.keymap.set :n :<leader>g (if fry.available? fry.grep ":Rg<cr>")
                  {:noremap true}))

;; https://coreyja.com/vim-spelling-suggestions-fzf/
(fn init-fzf-spell []
  (let [{:nvim_command nvim-command
         :nvim_create_user_command nvim-create-user-command} vim.api
        {: expand "fzf#run" fzf-run "fzf#wrap" fzf-wrap : spellsuggest} vim.fn
        sink #(nvim-command (.. "normal! \"_ciw" $1))
        fzf-spell #(fzf-run (fzf-wrap {:source (spellsuggest (expand :<cword>))
                                       : sink
                                       :window {:width 0.9 :height 0.6}}))]
    (nvim-create-user-command :FzfSpell fzf-spell {})
    (vim.keymap.set :n :z= ":FzfSpell<cr>" {:noremap true})))

(set vim.g.fzf_layout
     (if (not= "" (or vim.env.TMUX "")) {:tmux "80%,60%"}
         {:window {:width 0.8 :height 0.6}}))

(init-keymaps)
;; The builtin z= goes through vim.ui.select.
(if fry.available?
    (set vim.ui.select fry.select)
    (init-fzf-spell))

; (when (vim.fn.isdirectory :/opt/homebrew/opt/fzf/plugin)
;   (vim.opt.rtp:append :/opt/homebrew/opt/fzf)
;   (init-keymaps)
;   (init-fzf-spell))
