;; Apps like Discord register with LaunchServices without a PID, so omniwm
;; ignores their activations (PID -1). Follow those by bundle ID instead.

(local omniwm (require :omniwm))

(local log (hs.logger.new :pidless-apps :info))

(λ navigate-to-app [bundle-id]
  (omniwm.query [:windows :--bundle-id bundle-id :--sort :mru :--fields :id]
                #(case (?. $1 :windows 1 :id)
                   id (omniwm.run [:window :navigate id] #nil)
                   _ (log.w "omniwm has no window for" bundle-id))))

(λ on-app-event [_ event app]
  (when (and (= event hs.application.watcher.activated) app (= (app:pid) -1))
    (case (app:bundleID)
      bundle-id (navigate-to-app bundle-id))))

(λ start []
  "Starts the watcher and returns it, so the caller can keep it from being GC'ed"
  (doto (hs.application.watcher.new on-app-event)
    (: :start)))

{: start}
