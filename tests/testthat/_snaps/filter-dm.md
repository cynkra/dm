# data structure

    Code
      dm_more_complex() %>% dm_paste(options = c("select", "keys"))
    Message
      dm::dm(
        tf_1,
        tf_2,
        tf_3,
        tf_4,
        tf_5,
        tf_6,
        tf_7,
        tf_6_2,
        tf_4_2,
        a,
        b,
        c,
        d,
        e,
      ) %>%
        dm::dm_select(tf_1, a, b) %>%
        dm::dm_select(tf_2, c, d, e, e1) %>%
        dm::dm_select(tf_3, f, f1, g) %>%
        dm::dm_select(tf_4, h, i, j, j1) %>%
        dm::dm_select(tf_5, ww, k, l, m) %>%
        dm::dm_select(tf_6, zz, n, o) %>%
        dm::dm_select(tf_7, p, q) %>%
        dm::dm_select(tf_6_2, p, f, f1) %>%
        dm::dm_select(tf_4_2, r, s, t) %>%
        dm::dm_select(a, a_1, a_2) %>%
        dm::dm_select(b, b_1, b_2, b_3) %>%
        dm::dm_select(c, c_1) %>%
        dm::dm_select(d, d_1, b_1) %>%
        dm::dm_select(e, e_1, b_1) %>%
        dm::dm_add_pk(tf_1, a) %>%
        dm::dm_add_pk(tf_2, c) %>%
        dm::dm_add_pk(tf_3, c(f, f1)) %>%
        dm::dm_add_pk(tf_4, h) %>%
        dm::dm_add_pk(tf_5, k) %>%
        dm::dm_add_pk(tf_6, n) %>%
        dm::dm_add_pk(tf_6_2, p) %>%
        dm::dm_add_pk(tf_4_2, r) %>%
        dm::dm_add_pk(a, a_1) %>%
        dm::dm_add_pk(b, b_1) %>%
        dm::dm_add_pk(c, c_1) %>%
        dm::dm_add_pk(d, d_1) %>%
        dm::dm_add_pk(e, e_1) %>%
        dm::dm_add_fk(tf_2, d, tf_1) %>%
        dm::dm_add_fk(tf_2, c(e, e1), tf_3) %>%
        dm::dm_add_fk(tf_4, c(j, j1), tf_3) %>%
        dm::dm_add_fk(tf_6_2, c(f, f1), tf_3) %>%
        dm::dm_add_fk(tf_5, l, tf_4) %>%
        dm::dm_add_fk(tf_5, m, tf_6) %>%
        dm::dm_add_fk(tf_5, l, tf_4_2) %>%
        dm::dm_add_fk(b, b_2, a) %>%
        dm::dm_add_fk(d, b_1, b) %>%
        dm::dm_add_fk(e, b_1, b) %>%
        dm::dm_add_fk(b, b_3, c)

# filter plan for one filtered table

    Code
      # at the end: the filter moves from neighbor to neighbor
      dm_for_filter() %>% dm_filter(tf_1, a > 3) %>% get_filter_plan()
    Output
      <filter plan: 5 semi-joins>
      Inputs are the original tables with their own filters applied, or results of earlier steps.
      An arrow marks the final result for a table, tables without an arrow remain unchanged.
      
      Other tables, each from its neighbor towards the filtered tables:
        1. semi_join(tf_2, tf_1, by = c(d = "a")) -> tf_2
        2. semi_join(tf_3, tf_2 (step 1), by = c(f = "e", f1 = "e1")) -> tf_3
        3. semi_join(tf_4, tf_3 (step 2), by = c(j = "f", j1 = "f1")) -> tf_4
        4. semi_join(tf_5, tf_4 (step 3), by = c(l = "h")) -> tf_5
        5. semi_join(tf_6, tf_5 (step 4), by = c(n = "m")) -> tf_6
    Code
      # in the middle: the filter spreads in both directions
      dm_for_filter() %>% dm_filter(tf_3, g == "five") %>% get_filter_plan()
    Output
      <filter plan: 5 semi-joins>
      Inputs are the original tables with their own filters applied, or results of earlier steps.
      An arrow marks the final result for a table, tables without an arrow remain unchanged.
      
      Other tables, each from its neighbor towards the filtered tables:
        1. semi_join(tf_2, tf_3, by = c(e = "f", e1 = "f1")) -> tf_2
        2. semi_join(tf_4, tf_3, by = c(j = "f", j1 = "f1")) -> tf_4
        3. semi_join(tf_5, tf_4 (step 2), by = c(l = "h")) -> tf_5
        4. semi_join(tf_1, tf_2 (step 1), by = c(a = "d")) -> tf_1
        5. semi_join(tf_6, tf_5 (step 3), by = c(n = "m")) -> tf_6
    Code
      # in the center of a star, with a compound key
      nyc_comp() %>% dm_filter(flights, month == 1) %>% get_filter_plan()
    Output
      <filter plan: 4 semi-joins>
      Inputs are the original tables with their own filters applied, or results of earlier steps.
      An arrow marks the final result for a table, tables without an arrow remain unchanged.
      
      Other tables, each from its neighbor towards the filtered tables:
        1. semi_join(airlines, flights, by = c(carrier = "carrier")) -> airlines
        2. semi_join(airports, flights, by = c(faa = "dest")) -> airports
        3. semi_join(planes, flights, by = c(tailnum = "tailnum")) -> planes
        4. semi_join(weather, flights, by = c(origin = "origin", time_hour = "time_hour")) -> weather

# filter plan for several filtered tables in one component

    Code
      # neighbors: each reduces the other
      dm_for_filter() %>% dm_filter(tf_1, a > 3) %>% dm_filter(tf_2, d < 7) %>%
        get_filter_plan()
    Output
      <filter plan: 6 semi-joins>
      Inputs are the original tables with their own filters applied, or results of earlier steps.
      An arrow marks the final result for a table, tables without an arrow remain unchanged.
      
      Filtered tables and tables between them, each from the original tables:
        1. semi_join(tf_2, tf_1, by = c(d = "a")) -> tf_2
        2. semi_join(tf_1, tf_2, by = c(a = "d")) -> tf_1
      
      Other tables, each from its neighbor towards the filtered tables:
        3. semi_join(tf_3, tf_2 (step 1), by = c(f = "e", f1 = "e1")) -> tf_3
        4. semi_join(tf_4, tf_3 (step 3), by = c(j = "f", j1 = "f1")) -> tf_4
        5. semi_join(tf_5, tf_4 (step 4), by = c(l = "h")) -> tf_5
        6. semi_join(tf_6, tf_5 (step 5), by = c(n = "m")) -> tf_6
    Code
      # tf_4 and tf_5 are between the filtered tables, tf_1 and tf_2 are not
      dm_for_filter() %>% dm_filter(tf_3, g == "five") %>% dm_filter(tf_6, n ==
      "tree") %>% get_filter_plan()
    Output
      <filter plan: 14 semi-joins>
      Inputs are the original tables with their own filters applied, or results of earlier steps.
      An arrow marks the final result for a table, tables without an arrow remain unchanged.
      
      Filtered tables and tables between them, each from the original tables:
         1. semi_join(tf_5, tf_6, by = c(m = "n"))
         2. semi_join(tf_4, tf_3, by = c(j = "f", j1 = "f1"))
         3. semi_join(tf_4 (step 2), tf_5 (step 1), by = c(h = "l")) -> tf_4
         4. semi_join(tf_4, tf_3, by = c(j = "f", j1 = "f1"))
         5. semi_join(tf_5, tf_4 (step 4), by = c(l = "h"))
         6. semi_join(tf_5 (step 5), tf_6, by = c(m = "n")) -> tf_5
         7. semi_join(tf_5, tf_6, by = c(m = "n"))
         8. semi_join(tf_4, tf_5 (step 7), by = c(h = "l"))
         9. semi_join(tf_3, tf_4 (step 8), by = c(f = "j", f1 = "j1")) -> tf_3
        10. semi_join(tf_4, tf_3, by = c(j = "f", j1 = "f1"))
        11. semi_join(tf_5, tf_4 (step 10), by = c(l = "h"))
        12. semi_join(tf_6, tf_5 (step 11), by = c(n = "m")) -> tf_6
      
      Other tables, each from its neighbor towards the filtered tables:
        13. semi_join(tf_2, tf_3 (step 9), by = c(e = "f", e1 = "f1")) -> tf_2
        14. semi_join(tf_1, tf_2 (step 13), by = c(a = "d")) -> tf_1
    Code
      # three filtered tables around flights, which is between them
      dm_nycflights_small() %>% dm_filter(airlines, carrier == "UA") %>% dm_filter(
        airports, faa == "IAH") %>% dm_filter(planes, seats > 100) %>%
        get_filter_plan()
    Output
      <filter plan: 12 semi-joins>
      Inputs are the original tables with their own filters applied, or results of earlier steps.
      An arrow marks the final result for a table, tables without an arrow remain unchanged.
      
      Filtered tables and tables between them, each from the original tables:
         1. semi_join(flights, airlines, by = c(carrier = "carrier"))
         2. semi_join(flights (step 1), airports, by = c(dest = "faa"))
         3. semi_join(flights (step 2), planes, by = c(tailnum = "tailnum")) -> flights
         4. semi_join(flights, airports, by = c(dest = "faa"))
         5. semi_join(flights (step 4), planes, by = c(tailnum = "tailnum"))
         6. semi_join(airlines, flights (step 5), by = c(carrier = "carrier")) -> airlines
         7. semi_join(flights, airlines, by = c(carrier = "carrier"))
         8. semi_join(flights (step 7), planes, by = c(tailnum = "tailnum"))
         9. semi_join(airports, flights (step 8), by = c(faa = "dest")) -> airports
        10. semi_join(flights, airlines, by = c(carrier = "carrier"))
        11. semi_join(flights (step 10), airports, by = c(dest = "faa"))
        12. semi_join(planes, flights (step 11), by = c(tailnum = "tailnum")) -> planes

# filter plan for several components

    Code
      # a to e are not connected to the filtered table and remain unchanged
      dm_more_complex() %>% dm_filter(tf_6, n == "tree") %>% get_filter_plan()
    Output
      <filter plan: 7 semi-joins>
      Inputs are the original tables with their own filters applied, or results of earlier steps.
      An arrow marks the final result for a table, tables without an arrow remain unchanged.
      
      Other tables, each from its neighbor towards the filtered tables:
        1. semi_join(tf_5, tf_6, by = c(m = "n")) -> tf_5
        2. semi_join(tf_4, tf_5 (step 1), by = c(h = "l")) -> tf_4
        3. semi_join(tf_4_2, tf_5 (step 1), by = c(r = "l")) -> tf_4_2
        4. semi_join(tf_3, tf_4 (step 2), by = c(f = "j", f1 = "j1")) -> tf_3
        5. semi_join(tf_2, tf_3 (step 4), by = c(e = "f", e1 = "f1")) -> tf_2
        6. semi_join(tf_6_2, tf_3 (step 4), by = c(f = "f", f1 = "f1")) -> tf_6_2
        7. semi_join(tf_1, tf_2 (step 5), by = c(a = "d")) -> tf_1
    Code
      # filtered tables in both components do not affect each other
      dm_more_complex() %>% dm_filter(tf_6, n == "tree") %>% dm_filter(a, a_2 > 7) %>%
        get_filter_plan()
    Output
      <filter plan: 11 semi-joins>
      Inputs are the original tables with their own filters applied, or results of earlier steps.
      An arrow marks the final result for a table, tables without an arrow remain unchanged.
      
      Other tables, each from its neighbor towards the filtered tables:
         1. semi_join(tf_5, tf_6, by = c(m = "n")) -> tf_5
         2. semi_join(b, a, by = c(b_2 = "a_1")) -> b
         3. semi_join(d, b (step 2), by = c(b_1 = "b_1")) -> d
         4. semi_join(e, b (step 2), by = c(b_1 = "b_1")) -> e
         5. semi_join(tf_4, tf_5 (step 1), by = c(h = "l")) -> tf_4
         6. semi_join(tf_4_2, tf_5 (step 1), by = c(r = "l")) -> tf_4_2
         7. semi_join(c, b (step 2), by = c(c_1 = "b_3")) -> c
         8. semi_join(tf_3, tf_4 (step 5), by = c(f = "j", f1 = "j1")) -> tf_3
         9. semi_join(tf_2, tf_3 (step 8), by = c(e = "f", e1 = "f1")) -> tf_2
        10. semi_join(tf_6_2, tf_3 (step 8), by = c(f = "f", f1 = "f1")) -> tf_6_2
        11. semi_join(tf_1, tf_2 (step 9), by = c(a = "d")) -> tf_1

# filter plan without semi-joins

    Code
      # no filter, a cycle does not matter
      dm_for_filter_w_cycle() %>% get_filter_plan()
    Output
      <filter plan: 0 semi-joins>
      No semi-joins needed, all tables remain as they are after their own filters.
    Code
      # filtered table without foreign keys
      dm(tf_1 = tf_1(), tf_2 = tf_2()) %>% dm_filter(tf_1, a > 3) %>% get_filter_plan()
    Output
      <filter plan: 0 semi-joins>
      No semi-joins needed, all tables remain as they are after their own filters.

# filter plan is a tibble with one row per semi-join

    Code
      plan %>% as_tibble() %>% mutate(by = map_chr(by, deparse)) %>% as.data.frame()
    Output
          phase target    x x_step    y y_step                    by final
      1  inside   tf_5 tf_5     NA tf_4     NA            c(l = "h") FALSE
      2  inside   tf_5 tf_5      1 tf_6     NA            c(m = "n")  TRUE
      3  inside   tf_4 tf_5     NA tf_6     NA            c(m = "n") FALSE
      4  inside   tf_4 tf_4     NA tf_5      3            c(h = "l")  TRUE
      5  inside   tf_6 tf_5     NA tf_4     NA            c(l = "h") FALSE
      6  inside   tf_6 tf_6     NA tf_5      5            c(n = "m")  TRUE
      7 outside   tf_3 tf_3     NA tf_4      4 c(f = "j", f1 = "j1")  TRUE
      8 outside   tf_2 tf_2     NA tf_3      7 c(e = "f", e1 = "f1")  TRUE
      9 outside   tf_1 tf_1     NA tf_2      8            c(a = "d")  TRUE

# we get filtered/unfiltered tables with respective funs

    Code
      dm_for_filter() %>% dm_filter(tf_1 = a > 3 & a < 8) %>% dm_get_tables() %>% map(
        harmonize_tbl)
    Output
      $tf_1
      # A tibble: 4 x 2
            a b    
        <int> <chr>
      1     4 D    
      2     5 E    
      3     6 F    
      4     7 G    
      
      $tf_2
      # A tibble: 4 x 4
        c         d e        e1
        <chr> <int> <chr> <int>
      1 cat       7 F         6
      2 dog       6 E         5
      3 seal      4 F         6
      4 worm      5 G         7
      
      $tf_3
      # A tibble: 3 x 3
        f        f1 g    
        <chr> <int> <chr>
      1 E         5 four 
      2 F         6 five 
      3 G         7 six  
      
      $tf_4
      # A tibble: 3 x 4
        h     i     j        j1
        <chr> <chr> <chr> <int>
      1 c     five  E         5
      2 d     six   F         6
      3 e     seven F         6
      
      $tf_5
      # A tibble: 3 x 4
           ww     k l     m         
        <int> <int> <chr> <chr>     
      1     2     2 c     tree      
      2     2     3 d     streetlamp
      3     2     4 e     streetlamp
      
      $tf_6
      # A tibble: 2 x 3
           zz n          o    
        <int> <chr>      <chr>
      1     1 streetlamp h    
      2     1 tree       f    
      

# dm_filter() works as intended for inbetween table

    Code
      dm_for_filter() %>% dm_filter(tf_3 = g == "five") %>% dm_get_tables() %>% map(
        harmonize_tbl)
    Output
      $tf_1
      # A tibble: 2 x 2
            a b    
        <int> <chr>
      1     4 D    
      2     7 G    
      
      $tf_2
      # A tibble: 2 x 4
        c         d e        e1
        <chr> <int> <chr> <int>
      1 cat       7 F         6
      2 seal      4 F         6
      
      $tf_3
      # A tibble: 1 x 3
        f        f1 g    
        <chr> <int> <chr>
      1 F         6 five 
      
      $tf_4
      # A tibble: 2 x 4
        h     i     j        j1
        <chr> <chr> <chr> <int>
      1 d     six   F         6
      2 e     seven F         6
      
      $tf_5
      # A tibble: 2 x 4
           ww     k l     m         
        <int> <int> <chr> <chr>     
      1     2     3 d     streetlamp
      2     2     4 e     streetlamp
      
      $tf_6
      # A tibble: 1 x 3
           zz n          o    
        <int> <chr>      <chr>
      1     1 streetlamp h    
      

# dm_filter() output for compound keys

    Code
      nyc_comp() %>% dm_filter(flights = sched_dep_time <= 1200) %>% dm_nrow()
    Output
      airlines airports  flights   planes  weather 
            14       63      672      502       47 
    Code
      nyc_comp() %>% dm_filter(weather = pressure < 1020) %>% dm_nrow()
    Output
      airlines airports  flights   planes  weather 
             0        0        0        0        0 

