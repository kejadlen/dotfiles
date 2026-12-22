(local {: ok : provide :utils {: assert-bin : dirname : expand-path : sh!}}
       (require :frork))

(ok :brew)

(require :_defaults)

(ok :symlink "~/.config/git/config.macos" "~/.dotfiles/macos/gitconfig")

(let [src "~/.dotfiles/macos/DefaultKeyBinding.dict"
      dest "~/Library/KeyBindings/DefaultKeyBinding.dict"]
  (ok :directory "~/Library/KeyBindings")
  (ok :symlink dest src))

(let [mailmate "~/Library/Application Support/MailMate/"
      resources (.. mailmate :Resources/)]
  (ok :directory (dirname resources))
  (ok :symlink (.. resources :KeyBindings/Alpha.plist)
      "~/.dotfiles/macos/MailMate/KeyBindings.plist")
  (ok :symlink (.. mailmate :Tags.plist)
      "~/.dotfiles/macos/MailMate/Tags.plist"))

;; Glide reads native messaging manifests from its own directory, but apps
;; like 1Password only install them for Firefox.
(let [glide "~/Library/Application Support/Glide Browser"]
  (ok :directory glide)
  (ok :symlink (.. glide :/NativeMessagingHosts)
      "~/Library/Application Support/Mozilla/NativeMessagingHosts"))

;; Rex over ssh:// looks for rex in ~/.local/bin, outside the app bundle.
(ok :directory "~/.local/bin")
(ok :symlink "~/.local/bin/rex"
    "~/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex")

;; this is slow - maybe replace with a hand-rolled assertion type?
(ok :brew-bundle "~/.dotfiles/Brewfile")

(provide :dock {:status (fn []
                           ;; TODO install instead of asserting
                           (assert-bin :dockutil)
                           (let [out (sh! :dockutil :--list)
                                 items (icollect [line (out:gmatch "[^\n]+")]
                                         ;; ignore recent apps
                                         (if (not (line:match "%srecentApps%s"))
                                             (line:match "%S+")))]
                             (case items
                               [:Downloads] :present
                               _ (values :drifted
                                         {:expected :Downloads
                                          :actual (table.concat items " ")}))))
                 :create #(error "dock install not supported")
                 :update (fn []
                            (sh! :dockutil :--remove :all)
                            (sh! :dockutil :--add (expand-path "~/Downloads")
                                 :--view :auto :--display :stack :--sort
                                 :datemodified)
                            ;; TODO if we add handlers, do this there instead
                            (sh! :killall :Dock))})

(ok :dock)

;; Hammerspoon uses Lua 5.4, but brew's lua formula tracks the latest
;; version. Configure luarocks to find lua@5.4 and install fennel there
;; so Hammerspoon can require it.
(sh! :luarocks :--lua-version=5.4 :--local :config :variables.LUA
     "/opt/homebrew/opt/lua@5.4/bin/lua")

(sh! :luarocks :--lua-version=5.4 :--local :config :variables.LUA_DIR
     "/opt/homebrew/opt/lua@5.4")

(sh! :luarocks :--lua-version=5.4 :--local :install :fennel)

;; TODO
;; - install numderline fonts
