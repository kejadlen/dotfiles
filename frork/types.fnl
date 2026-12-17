(local {: provide :utils {: chomp : sh}} (require :frork))

(provide :defaults (let [defaults #(let [(output _ rc) (sh :defaults $...)]
                                      (values (chomp output) rc))]
                      {:status (fn [domain key typ val]
                                 ;; (assert-bin :defaults)
                                 (if (or (= typ :dictionary) (= typ :array))
                                     ;; I don't need this (yet), so defer implementation
                                     (error :todo))
                                 (let [normalize-value (fn [typ val]
                                                         (case [typ val]
                                                           [:boolean :1] :true
                                                           [:boolean :0] :false
                                                           _ (val:gsub "\\\\"
                                                                       "\\")))
                                       normalize-type #(or (. {:bool :boolean
                                                               :int :integer}
                                                              $1)
                                                           $1)
                                       (current-value rc) (defaults :read
                                                            domain
                                                            key)
                                       ;; extract the type from the "Type is {type}" output
                                       current-type (accumulate [t nil m (: (defaults :read-type
                                                                              domain
                                                                              key)
                                                                            :gmatch
                                                                            "%S+")]
                                                      m)]
                                   (if (not= rc 0)
                                       :absent
                                       (or (not= current-type
                                                 (normalize-type typ))
                                           (not= (normalize-value current-type
                                                                  current-value)
                                                 (tostring val)))
                                       (values :drifted
                                               {:expected (tostring val)
                                                :actual (normalize-value current-type
                                                                         current-value)})
                                       :present)))
                       :create #(defaults :write $1 $2 (.. "-" $3) (tostring $4))
                       :update #(defaults :write $1 $2 (.. "-" $3) (tostring $4))
                       :remove #(defaults :delete $1 $2)}))
