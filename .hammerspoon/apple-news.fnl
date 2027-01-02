(local log (hs.logger.new :apple-news :info))

(λ fail [message]
  (log.e message)
  (: (hs.notify.new {:title "Open in News" :informativeText message}) :send))

(λ open [url]
  "Opens the article at `url` in Apple News, via News's own share extension"
  (let [items [(hs.sharing.URL url)]
        share (hs.sharing.newShare :com.apple.news.openinnews)]
    (if (and share (share:canShareItems items))
        (do
          (share:callback (fn [_ event _ ?err]
                            (when (= event :didFail)
                              (fail (.. url ": " (or ?err "unknown error"))))))
          (share:shareItems items))
        (fail (.. "Can't share " url)))))

(λ start []
  "Handles hammerspoon://open-in-news?url=<percent-encoded URL>"
  (hs.urlevent.bind :open-in-news
                    (fn [_ {: url}]
                      (if (and url (url:match "^https?://"))
                          (open url)
                          (fail (.. "Not a web URL: " (tostring url)))))))

{: start}
