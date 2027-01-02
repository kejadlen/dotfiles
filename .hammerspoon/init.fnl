;; fennel-ls doesn't support arbitrary allowed globals, so
;; unwrap `hs` here to localize it to just one place
(local {: eventtap
        : execute
        :fnutils {: map}
        : fs
        : hotkey
        : loadSpoon
        : logger
        : notify
        : pasteboard
        : pathwatcher
        : screen
        : urlevent
        : window} hs)

;; Enables the `hs` CLI, which drives this config from a shell.
(require :hs.ipc)

(local log (logger.new :init :info))
; (set logger.defaultLogLevel :info)

(local {: mash : smash : modal-bind} (require :hotkey))
(local {: chomp : debounce : paste : replace-selection : run} (require :utils))
(local little-browser (require :little-browser))

;; debugging
; (hotkey.bind mash :d #(little-browser.open "https://google.com"))

;; ⌘⌥V - defeat paste blocking
(hotkey.bind [:cmd :alt] :v #(eventtap.keyStrokes (pasteboard.getContents)))

;; ⌘⌥⌃E - edit selected text in neovide, inspired by quickcursor (hence the temporary filenme)
(let [editor "/opt/homebrew/bin/neovide --no-fork"
      cb (fn [text]
           (let [home (os.getenv :HOME)
                 date (chomp (run "date -Iseconds -u"))
                 file (.. home :/.quickcursor. date)]
             (pasteboard.setContents text)
             (run (.. "pbpaste > " file) (.. editor " " file)
                  (.. "pbcopy < " file) (.. "rm " file))
             (pasteboard.getContents)))]
  (hotkey.bind mash :e #(replace-selection cb)))

;; mash-, modal hotkeys
(modal-bind mash "," nil
            ;; mash-, mash-l: create a markdown link using the selected
            ;; text as the title and pastboard contents as the link
            [[mash
              :l
              nil
              (fn []
                (replace-selection #(.. "[" $1 "]" "(" $2 ")")))]])

;;; quitter

(let [quitter (require :quitter)]
  (quitter:start))

;;; reload sketchybar on screen changes

(set _G.screen-watcher
     (screen.watcher.new (debounce 1.0
                                   (fn []
                                     (log.i "Screen configuration changed, reloading sketchybar")
                                     (execute "/opt/homebrew/bin/sketchybar --reload")))))

(_G.screen-watcher:start)

;;; push omniwm workspace changes to sketchybar

;; --reconnect rides out omniwm restarts, so this only restarts the watch when
;; omniwmctl itself exits.
(fn watch-omniwm []
  (set _G.omniwm-watcher
       (hs.task.new (.. (os.getenv :HOME) :/.nix-profile/bin/omniwmctl)
                    (fn [rc out err]
                      (log.w "omniwmctl watch exited" rc out err)
                      ;; An unreferenced timer can be collected before it fires.
                      (set _G.omniwm-retry (hs.timer.doAfter 5 watch-omniwm)))
                    [:watch
                     "workspace-bar,active-workspace"
                     :--reconnect
                     :--exec
                     :/opt/homebrew/bin/sketchybar
                     :--trigger
                     :omniwm_workspace_change]))
  (_G.omniwm-watcher:start))

(watch-omniwm)

(let [{: start} (require :pidless-apps)]
  (set _G.pidless-apps-watcher (start)))

(let [{: start} (require :apple-news)]
  (start))

;;; wm

(let [{: init : step} (require :wm)]
  (init)
  (hotkey.bind mash :m step))

;;; Spoons

(loadSpoon :SpoonInstall)
(local {:SpoonInstall Install} spoon)
(set Install.use_syncinstall true)

(set window.animationDuration 0.0)

(Install:andUse :SleepCorners {:config {:feedbackSize 25 :neverSleepCorner "*"}
                               :start true})

(fn sanitize-url [url]
  ;; Skip trurl when it would do harm without benefit:
  ;; - AWS SSO URLs — trurl encodes slashes in hash-routed fragments.
  ;; - Query-less URLs — tracking params only live in the query, so there
  ;;   is nothing to trim, and trurl percent-encodes path colons
  ;;   (e.g. bsky's `did:plc:…` becomes `did%3aplc%3a…`).
  (if (or (string.match url "%.awsapps%.com/start/#/")
          (not (string.find url "?" 1 true)))
      url
      (let [tracking-params [:utm_* :uta_* :fbclid :gclid]
            trurl-cmd (.. :/opt/homebrew/bin/trurl " "
                          (table.concat (map tracking-params
                                             #(.. "--qtrim " $1))
                                        " "))]
        (chomp (execute (.. trurl-cmd " --url \"" url "\""))))))

(fn old-reddit [url]
  ;; old.reddit.com doesn't serve /media or resolve /s/ share links.
  (let [path (string.match url "^https?://www%.reddit%.com(/?[^?#]*)")]
    (if (or (= nil path)
            (string.match path "^/media")
            (string.match path "^/r/[^/]+/s/")
            (string.match path "^/u/[^/]+/s/")
            (string.match path "^/user/[^/]+/s/"))
        url
        (pick-values 1 (string.gsub url "://www%.reddit%.com"
                                    "://old.reddit.com" 1)))))

(let [handlers {:firefox-dev :org.mozilla.firefoxdeveloperedition
                :firefox :org.mozilla.firefox
                :glide :app.glide-browser.glide
                :safari :com.apple.Safari
                :zoom :us.zoom.xos}
      ;; domains to be opened in Safari, most for Apple Pay
      safari-domains [:apps.apple.com
                      :account.apple.com
                      :goodluckbread.com
                      :patagonia.com
                      :squareupmessagine.com
                      :store.apple.com]
      safari-patterns (icollect [_ domain (ipairs safari-domains)]
                        (.. "^https://(.*%.?)" (string.gsub domain "%." "%%.")
                            "/?"))
      url-patterns [["^https://(.*%.?)zoom.us/j/%d+" handlers.zoom]
                    [safari-patterns handlers.safari]]
      ;; Function decoders get the original URL, not earlier decoders'
      ;; output, so every rewrite has to happen in this one function.
      url-redir-decoders [[:rewrite #(sanitize-url (old-reddit $4)) nil true]]]
  (Install:andUse :URLDispatcher {:config {:url_patterns url-patterns
                                           :url_redir_decoders url-redir-decoders
                                           :default_handler little-browser.open
                                           :set_system_handler true}
                                  :start true}))

(Install:andUse :ReloadConfiguration {:start true})

;; Local overrides
(when (fs.attributes :local.fnl)
  (require :local))

(let [n (notify.new {:title :Hammerspoon
                     :informativeText "Config loaded"
                     :withdrawAfter 2})]
  (n:send))

;; hold onto globals so they don't get GC'ed?
{}
