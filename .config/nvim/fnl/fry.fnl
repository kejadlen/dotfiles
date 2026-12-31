;; Pickers that run fry in a Rex float.

(fn env? [name]
  (not= "" (or (os.getenv name) "")))

(local available? (and (env? :REX_BLOCK) (not (env? :TMUX))))

(local runner (.. (os.getenv :HOME) "/.dotfiles/bin/,nvim-fry"))

;; The same keys as fzf.vim's default g:fzf_action.
(local open-keys "ctrl-t,ctrl-v,ctrl-x")
(local open-commands {:enter "buffer %d"
                      :ctrl-t "tab sbuffer %d"
                      :ctrl-v "vertical sbuffer %d"
                      :ctrl-x "sbuffer %d"})

;; Pickers still waiting for an answer, by the ID their float reports with.
(local pending {})
(var last-id 0)

;; Calls the picker's on-done once, with no arguments for a cancel.
(fn finish [id ...]
  (let [picker (. pending id)]
    (when picker
      (tset pending id nil)
      (when picker.list-file (os.remove picker.list-file))
      (picker.on-done ...))))

;; ,nvim-fry calls accept and cancel over RPC. Scheduled, so that a prompt such
;; as the swap file one doesn't leave the float waiting for an answer.
(fn accept [id key picks]
  (vim.schedule #(finish id key picks))
  "")

(fn cancel [id]
  (vim.schedule #(finish id))
  "")

;; Prints "LINE<TAB>START<TAB>NAME", then the text, for preview-command.
(fn preview [id value]
  (let [picker (. pending id)
        {: lines : line : name} (picker.preview value)
        start (math.max 1 (- line 10))]
    (.. (table.concat [line start name] "\t") "\n"
        (table.concat lines "\n" 1 (math.min (length lines) (+ line 200))))))

(fn preview-command [id]
  (.. "nvim --server " (vim.fn.shellescape vim.v.servername)
      " --remote-expr \"v:lua.require'fry'.preview(" id ", \"{}\")\""
      " | { IFS='\t' read -r line start name;"
      " bat -n --color=always --file-name \"$name\""
      " --highlight-line \"$line\" --line-range \"$start:\"; }"))

;; on-done takes the accept key and a list of values, or nothing for a cancel.
;; source is a shell command, or a list of records. preview, if any, takes a
;; record's value, which has to be a number, and returns its lines, the line to
;; show, and a file name.
(fn pick [{: label : source : options : on-done &as picker}]
  (set last-id (+ last-id 1))
  (let [id last-id
        opener vim.env.REX_BLOCK
        source (if (= (type source) :table)
                   (let [file (vim.fn.tempname)]
                     (vim.fn.writefile source file)
                     (set picker.list-file file)
                     (.. "cat " (vim.fn.shellescape file)))
                   source)
        options (if picker.preview
                    (vim.list_extend [:--preview (preview-command id)] options)
                    options)
        ;; A float starts with Rex's bare PATH, which lacks fd, fry, and nvim.
        command [:/usr/bin/env (.. "PATH=" vim.env.PATH)
                 (.. "RIPGREP_CONFIG_PATH=" (or vim.env.RIPGREP_CONFIG_PATH ""))
                 runner vim.v.servername opener (tostring id) source
                 (unpack options)]
        ;; Centered at 80% x 60%, the same box as the other Rex floats.
        request {:bounds [0.1 0.2 0.8 0.6]
                 :focus true
                 :layout {:block {:flavor :com.superlogical.terminal.shell
                                  : label
                                  :options {: command
                                            :cwd (vim.fn.getcwd)
                                            :shell :none}}}}]
    (tset pending id picker)
    (vim.system [:rex :api :call :-s opener :session.new_layer
                 (vim.json.encode request)]
                {:text true}
                (vim.schedule_wrap
                  (fn [result]
                    (when (not= result.code 0)
                      (vim.notify (.. "Couldn't open the picker: " result.stderr)
                                  vim.log.levels.ERROR)
                      (finish id)))))))

(fn open-buffer [key buffer]
  (vim.cmd (string.format (. open-commands key) buffer)))

;; Not :edit, which fails on the current file when it has unsaved changes.
(fn open-file [key path]
  (let [buffer (vim.fn.bufadd (vim.fn.fnamemodify path ":."))]
    (tset (. vim.bo buffer) :buflisted true)
    (open-buffer key buffer)))

(fn files []
  (let [cwd (vim.fn.getcwd)]
    ;; Source, preview, and frecency match ,f, so the two share picks.
    (pick {:label :files
           :source "fd --type f --strip-cwd-prefix --hidden --follow --exclude .git"
           :options [:--multi :--accept open-keys :--frecency :cwd
                     :--preview "bat -n --color=always {}"]
           :on-done (fn [key paths]
                      (each [_ path (ipairs (or paths []))]
                        (open-file key (.. cwd "/" path))))})))

;; Opens one location, or sends several to the quickfix list. Locations are
;; setqflist() items, with a pattern in place of lnum and col for some tags.
(fn open-locations [key title locations]
  (case locations
    [location nil]
    (do
      (vim.cmd "normal! m'")
      (open-file key location.filename)
      (if location.pattern
          (do
            (vim.fn.cursor 1 1)
            (vim.fn.search location.pattern :cw))
          (vim.fn.cursor location.lnum (or location.col 1)))
      (vim.cmd "normal! zvzz"))
    [first]
    (do
      (when (not= key :enter)
        (open-file key first.filename))
      (vim.fn.setqflist [] " " {: title :items locations})
      (vim.cmd "botright copen | wincmd p | cfirst")
      (vim.cmd "normal! zvzz"))))

(fn grep-location [cwd record]
  (let [(path lnum col text) (record:match "^(.-):(%d+):(%d+):(.*)$")]
    {:filename (.. cwd "/" path)
     :lnum (tonumber lnum)
     :col (tonumber col)
     : text}))

;; Splits PATH:LINE:COLUMN:TEXT in the shell, since the file on disk is what
;; ripgrep searched.
(local grep-preview (.. "r={}; path=${r%%:*}; r=${r#*:}; line=${r%%:*};"
                        " start=$((line > 10 ? line - 10 : 1));"
                        " bat -n --color=always --highlight-line \"$line\""
                        " --line-range \"$start:\" -- \"$path\""))

(fn grep []
  (let [cwd (vim.fn.getcwd)]
    (pick {:label :grep
           :source "rg --column --line-number --no-heading --color=never --smart-case -- ''"
           :options [:--multi :--accept open-keys :--preview grep-preview]
           :on-done (fn [key records]
                      (when key
                        (open-locations key :grep
                                        (vim.tbl_map #(grep-location cwd $1)
                                                     records))))})))

(fn buffer-lines [buffer]
  (let [name (vim.api.nvim_buf_get_name buffer)]
    (if (vim.api.nvim_buf_is_loaded buffer)
        (vim.api.nvim_buf_get_lines buffer 0 -1 false)
        (= 1 (vim.fn.filereadable name)) (vim.fn.readfile name)
        [])))

(fn buffer-preview [buffer line]
  {:lines (buffer-lines buffer)
   :line (math.max 1 line)
   :name (vim.api.nvim_buf_get_name buffer)})

;; Most recently used first, but with the current buffer last, so that Enter
;; alone goes back to the previous one.
(fn listed-buffers []
  (let [current (vim.api.nvim_get_current_buf)
        alternate (vim.fn.bufnr "#")
        rank #(if (= $1.bufnr current) 2 (= $1.bufnr alternate) 0 1)
        buffers (vim.tbl_filter #(not= (. vim.bo $1.bufnr :filetype) :qf)
                                (vim.fn.getbufinfo {:buflisted 1}))]
    (table.sort buffers
                (fn [a b]
                  (if (not= (rank a) (rank b)) (< (rank a) (rank b))
                      (not= a.lastused b.lastused) (> a.lastused b.lastused)
                      (< a.bufnr b.bufnr))))
    buffers))

(fn buffer-record [{: bufnr : name : changed}]
  (string.format "%d\t%s%s" bufnr
                 (if (= name "") "[No Name]" (vim.fn.fnamemodify name ":~:."))
                 (if (= changed 1) " [+]" "")))

(fn buffers []
  (pick {:label :buffers
         :source (vim.tbl_map buffer-record (listed-buffers))
         :options [:--multi :--accept open-keys :--keyed]
         :preview #(buffer-preview $1 (. (vim.fn.getbufinfo $1) 1 :lnum))
         :on-done (fn [key buffers]
                    (each [_ buffer (ipairs (or buffers []))]
                      (open-buffer key (tonumber buffer))))}))

;; A tag's address is a line number or a search such as /^text$/, or both as
;; 12;/^text$/. Only ^ and $ are special in the search, hence \V.
(fn tag-location [{: name : filename : cmd}]
  (let [filename (vim.fn.fnamemodify filename ":p")
        search (cmd:match "^%d*;?[/?](.*)[/?]$")]
    (if search
        (let [body (-> search (: :gsub "^%^" "") (: :gsub "%$$" "")
                       (: :gsub "\\([/?])" "%1"))]
          {: filename
           :text name
           :pattern (.. (if (search:match "^%^") "^" "") "\\V" body
                        (if (search:match "%$$") "\\$" ""))})
        {: filename :text name :lnum (tonumber (cmd:match "%d+"))})))

(fn tag-preview [tag]
  (let [{: filename : lnum : pattern} (tag-location tag)
        lines (if (= 1 (vim.fn.filereadable filename)) (vim.fn.readfile filename)
                  [])]
    {: lines
     :line (math.max 1 (or lnum (+ 1 (vim.fn.match lines pattern))))
     :name filename}))

;; Reads the tag files even where an LSP client has set 'tagfunc'.
(fn all-tags []
  (let [tagfunc vim.bo.tagfunc]
    (set vim.bo.tagfunc "")
    (let [(ok tags) (pcall vim.fn.taglist "." (vim.fn.expand "%:p"))]
      (set vim.bo.tagfunc tagfunc)
      (if ok tags (error tags)))))

(fn tag-record [i {: name : filename : kind}]
  (string.format "%d\t%s  %s  %s" i name (vim.fn.fnamemodify filename ":~:.")
                 (or kind "")))

(fn open-tags [key tags]
  (let [[_ line column offset] (vim.fn.getpos ".")
        from [(vim.api.nvim_get_current_buf) line column offset]]
    (open-locations key :tags (vim.tbl_map tag-location tags))
    ;; Lets ctrl-t come back here, as after :tag.
    (when (= (length tags) 1)
      (vim.fn.settagstack 0 {:items [{:tagname (. tags 1 :name) : from}]} :t))))

(fn tags []
  (if (= 0 (length (vim.fn.tagfiles)))
      (vim.notify "No tags file found. Generate one with ctags -R."
                  vim.log.levels.WARN)
      (let [tags (all-tags)]
        (pick {:label :tags
               :source (icollect [i tag (ipairs tags)] (tag-record i tag))
               :options [:--multi :--accept open-keys :--keyed]
               :preview #(tag-preview (. tags $1))
               :on-done (fn [key indexes]
                          (when key
                            (open-tags key (vim.tbl_map #(. tags (tonumber $1))
                                                        indexes))))}))))

;; Replaces vim.ui.select, which z=, :tselect, and LSP code actions go through.
(fn select [items opts on-choice]
  (let [{: prompt : format_item : preview_item} (or opts {})
        format-item (or format_item tostring)
        records (icollect [i item (ipairs items)]
                  (.. i "\t" (string.gsub (format-item item) "\n" " ")))]
    (pick {:label :select
           :source records
           :options [:--accept :enter :--keyed
                     :--header (or prompt "Select one of:")]
           :preview (when preview_item
                      #(let [{: buf : pos} (preview_item (. items $1))]
                         (if buf
                             (buffer-preview buf (if pos (. pos 1) 1))
                             {:lines [] :line 1 :name ""})))
           :on-done (fn [_ indexes]
                      (let [index (tonumber (?. indexes 1))]
                        (on-choice (. items index) index)))})))

{: available?
 : files
 : buffers
 : grep
 : tags
 : select
 : accept
 : cancel
 : preview}
