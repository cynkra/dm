# dm_financial() has the expected structure

    Code
      names(financial)
    Output
      [1] "accounts"  "cards"     "clients"   "disps"     "districts" "loans"    
      [7] "orders"    "trans"    
    Code
      dm_get_all_pks(financial)
    Output
      # A tibble: 8 x 3
        table     pk_col autoincrement
        <chr>     <keys> <lgl>        
      1 accounts  id     FALSE        
      2 cards     id     FALSE        
      3 clients   id     FALSE        
      4 disps     id     FALSE        
      5 districts id     FALSE        
      6 loans     id     FALSE        
      7 orders    id     FALSE        
      8 trans     id     FALSE        
    Code
      dm_get_all_fks(financial)
    Output
      # A tibble: 7 x 5
        child_table child_fk_cols parent_table parent_key_cols on_delete
        <chr>       <keys>        <chr>        <keys>          <chr>    
      1 loans       account_id    accounts     id              no_action
      2 orders      account_id    accounts     id              no_action
      3 disps       account_id    accounts     id              no_action
      4 trans       account_id    accounts     id              no_action
      5 disps       client_id     clients      id              no_action
      6 cards       disp_id       disps        id              no_action
      7 accounts    district_id   districts    id              no_action
    Code
      dm_nrow(financial)
    Output
       accounts     cards   clients     disps districts     loans    orders     trans 
           4500       892      5369      5369        77       682      6471     14249 

