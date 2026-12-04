(local {: chomp} (require :utils))

(local log (hs.logger.new :omniwm :info))

(local omniwmctl (.. (os.getenv :HOME) :/.nix-profile/bin/omniwmctl))

;; Never run these synchronously. Opening a URL activates Hammerspoon, and a
;; window manager answers an activation by querying the app over the
;; accessibility API. A blocking hs.execute deadlocks the two until the
;; window manager's AX timeout fires.
(λ run [args cb]
  "Calls `cb` with omniwmctl's output, or nil when it fails"
  (let [on-exit (fn [rc out err]
                  (let [out (chomp (.. out err))]
                    (if (or (= rc 0) (out:find :no_change 1 true))
                        (cb out)
                        (do
                          (log.w :omniwmctl (table.concat args " ") "failed:"
                                 out)
                          (cb)))))]
    (: (hs.task.new omniwmctl on-exit args) :start)))

(λ query [args cb]
  "Calls `cb` with the query's decoded payload, or nil when it fails"
  (run (doto (icollect [_ a (ipairs args) &into [:query]] a)
         (table.insert :--format)
         (table.insert :json))
       #(cb (-?> $1 (hs.json.decode) (?. :result :payload)))))

{: run : query}
