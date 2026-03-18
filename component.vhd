    library IEEE;
    use IEEE.STD_LOGIC_1164.ALL;
    USE IEEE.NUMERIC_STD.ALL;

    entity project_reti_logiche is
        Port (  
             i_clk   : in std_logic;
             i_rst   : in std_logic;
             i_start : in std_logic;
             i_add   : in std_logic_vector(15 downto 0);
             o_done  : out std_logic;
             o_mem_addr : out std_logic_vector(15 downto 0); 
             i_mem_data : in std_logic_vector(7 downto 0);
             o_mem_data : out std_logic_vector(7 downto 0);
             o_mem_we : out std_logic;
             o_mem_en : out std_logic
             );
    
    end project_reti_logiche;
    
    architecture Behavioral of project_reti_logiche is
        -- reg k
        signal o_k : std_logic_vector(15 downto 0);
        signal i_k : std_logic_vector(7 downto 0);
        signal k_en, k_sel : std_logic;
        -- state
        type state_type is (IDLE,  END_RESET, START, S0,  R_K1, R_K0, R_S, S1,  SEL_F, R_EN, R_C0, R_C1, R_C2, R_C3, R_C4, R_C5, R_C6, R_W3, R_W4, R_W5, R_W6, S2, WRITE, S3, S4,READ, DONE);
        signal curr_state : state_type;
        -- counter 
        signal o_counter : std_logic_vector(15 downto 0);
        signal counter_en : std_logic;
        signal counter_sel : std_logic_vector(1 downto 0);
        -- address calculator
        signal o_add_calc: std_logic_vector(15 downto 0);
        signal add_calc_we : std_logic;
        signal add_calc_en : std_logic;
        -- reg s
        signal o_s : std_logic_vector(7 downto 0);
        signal i_s : std_logic_vector(7 downto 0);
        signal s_en : std_logic;
        -- coeff
        type byte_array is array (0 to 6) of std_logic_vector(7 downto 0);
        signal c_en : std_logic_vector(6 downto 0);
        signal i_c_arr : byte_array;
        signal o_c_arr : byte_array;
        -- inputs
        signal o_w_arr : byte_array;
        signal i_w : std_logic_vector(7 downto 0);
        signal w_en : std_logic;
        signal w_sel : std_logic;
        -- differential filter  
        signal i_f : byte_array;
        signal o_f : std_logic_vector(7 downto 0);
        signal s_counter_stop :std_logic_vector(15 downto 0);
        signal s_counter_final :std_logic_vector(15 downto 0);
        signal s_limit :std_logic_vector(15 downto 0);
    begin
        -- memorizzazione di k
        i_k <= i_mem_data;
        process(i_rst, i_clk) is
        -- sequenziale
        begin
            if i_rst = '1' then
                o_k <= (others => '0');
            elsif rising_edge(i_clk) then
                if i_start= '0' then
                   o_k <= (others => '0');
                elsif k_en = '1' then 
                    if k_sel = '1' then
                        o_k(15 downto 8) <= i_k;
                    else
                        o_k(7 downto 0) <= i_k;
                    end if;
                end if;
            end if;
        end process;
        
        -- memorizzazione di s
        process(i_rst, i_clk) is
        --sequenziale
        begin
            if i_rst = '1'  then
               o_s <= (others => '0');
            elsif rising_edge(i_clk) then
                if i_start= '0' then
                    o_s <= (others => '0');
                elsif s_en = '1' then 
                    o_s <= i_s;
                end if;               
            end if;
        end process;
        
        i_s <= i_mem_data;
        
        -- memorizzazione dei coefficienti 
        gen_coeff : for idx in 0 to 6 generate
        begin
        --sequenziale
            process(i_clk, i_rst)
            begin
                if i_rst = '1'  then
                    o_c_arr(idx) <= (others => '0');
                elsif rising_edge(i_clk) then
                    if i_start='0' then
                        o_c_arr(idx) <= (others => '0');
                    elsif c_en(idx) = '1' then
                        o_c_arr(idx) <= i_c_arr(idx);
                    end if;
                end if;
            end process;
        end generate;
        
        -- collegare i coeff. a i_mem_data
        gen_i_c_arr : for i in 0 to 6 generate
            i_c_arr(i) <= i_mem_data;
        end generate gen_i_c_arr; 
        
        -- shift register: w0, ..., w6 costituiscono la finestra a scorrimento degli input
        process(i_clk, i_rst) is
        -- processo sequenziale
        begin
            if i_rst = '1'  then
                for i in 0 to 6 loop
                    o_w_arr(i) <= (others => '0');
                end loop;
            elsif rising_edge(i_clk) then
                if i_start= '0' then
                    for i in 0 to 6 loop
                         o_w_arr(i) <= (others => '0');
                    end loop;
                elsif w_en = '1' then
                    for i in 0 to 5 loop
                        o_w_arr(i) <= o_w_arr(i + 1);
                    end loop;
                    if w_sel = '1' then
                        o_w_arr(6) <= i_w;
                    else
                        o_w_arr(6) <= (others => '0');
                    end if;
                end if;
            end if;
        end process;
        
        i_w <= i_mem_data;
 
       -- counter       
       -- counter è '10' quando ordine 5, cioè per non leggere 7 coeff di ordine 3, tutti altri casi counter si incrementa di 1 se è '01'  
       process(i_rst, i_clk)
       -- sequenziale
            begin
               if i_rst = '1' then
                    o_counter <= (others => '0');
               elsif rising_edge(i_clk) then
                    if i_start='0' then
                        o_counter <= (others => '0');
                    elsif counter_en  = '1' then
                        case counter_sel is
                            when "00" => o_counter <= (others => '0');
                            when "01" => o_counter <= std_logic_vector(unsigned(o_counter)+1);
                            when "10" => o_counter <= std_logic_vector(unsigned(o_counter)+8);
                            when others =>
                        end case;
                    end if;
                end if;
        end process;
        
        
        -- S_COUNTER_FINAL --> serve quando si smette di leggere i nuovi dati
        -- S_COUNTER_STOP  --> serve quando si termina la lettura
        -- S_LIMIT         --> serve per evitare overflow
        process(i_clk, i_rst)
            begin
            if i_rst = '1' then
                s_counter_final <= (others => '0');
                s_counter_stop  <= (others => '0');
                s_limit <=(others => '0');
            elsif rising_edge(i_clk) then
                if i_start = '0' then
                    s_counter_final <= (others => '0');
                    s_counter_stop  <= (others => '0');
                    s_limit <=(others => '0');
                elsif curr_state = SEL_F then 
                    s_counter_final <= std_logic_vector(unsigned(o_k) + 21); 
                    s_counter_stop  <= std_logic_vector(unsigned(o_k) + 17);
                    s_limit <= std_logic_vector(65535- unsigned(i_add)- unsigned(o_k)+4);
                end if;
            end if;
        end process;
        
        -- address calcular 
        -- Calcola gli indirizzi, se add_calc_we si attiva in caso di scrittura
        process(i_add, o_counter, add_calc_we, add_calc_en, o_k)
        -- combinatoria
        begin
            if add_calc_en = '1' then 
                if add_calc_we = '1' then
                    o_add_calc <= std_logic_vector(unsigned(i_add)+ unsigned(o_counter)+unsigned(o_k)-3);
                else
                    o_add_calc <= std_logic_vector(unsigned(i_add)+ unsigned(o_counter));
                end if;
            else
                 o_add_calc <=(others=>'0');
            end if;
        end process; 
        
        o_mem_addr <= o_add_calc;
        
        -- FSM
        -- IDLE  --> STATO DI RIPOSO        END_RESET --> ASPETTA IL SEGNALE DI AVVIO
        -- START --> INIZIA ELABORAZIONE    DONE      --> FINE L'ELABORAZIONE
        -- SEL_F --> SELEZIONE DI COEFF     K1 k0     --> MEMORIZZAZIONE DI NUMERO DI INPUT
        -- R_C0, R_C1, R_C2, R_C3, R_C4, R_C5, R_C6 --> MEMORIZZAZIONE DI COEFF
        -- S     --> MEMORIZZAZIONE DI S    R_W3, R_W4, R_W5, R_W6 --> LETTURA DI INPUT    
        -- WRITE --> SCRITTURA              READ --> LETTURA 
        -- S0,S1,S2,S3,S4--> stati ausiliari che alzano segnali che devono essere letti al ciclo di clock successivo
        process(i_rst, i_clk) is
        -- sequenziale
        begin
            if i_rst = '1'  then 
                curr_state <= IDLE;
            elsif rising_edge(i_clk) then
                case curr_state is
                    when IDLE =>
                        curr_state <= END_RESET;
                    when END_RESET =>
                        if i_start = '1' then
                            curr_state <= START;
                        end if; 
                    when START =>
                        curr_state <= S0;
                    when S0 =>
                        curr_state <= R_K1;
                    when R_K1 =>
                        curr_state <= R_K0;
                    when R_K0 =>
                        curr_state <= R_S;    
                    when R_S =>
                        curr_state <= SEL_F;
                    when SEL_F =>
                        curr_state <= S1;
                    when S1 =>
                        curr_state <= R_C0; 
                    when R_C0 =>
                        curr_state <= R_C1;                    
                    when R_C1 =>
                        curr_state <= R_C2;                    
                    when R_C2 =>
                        curr_state <= R_C3;                    
                    when R_C3 =>
                        curr_state <= R_C4;                   
                    when R_C4 =>
                        curr_state <= R_C5;                  
                    when R_C5 =>
                        curr_state <= R_C6;
                    when R_C6 =>
                        curr_state <= R_W3;
                    when R_W3 =>
                        curr_state <= R_W4;                    
                    when R_W4 =>
                        curr_state <= R_W5;
                    when R_W5 =>
                        curr_state <= R_W6;
                    when R_W6 =>
                        curr_state <= S2;
                    when S2=>
                         curr_state <= WRITE;
                    when WRITE =>
                        curr_state <= S3;
                    when S3 =>
                        if o_counter = s_counter_final or o_counter = s_limit then
                            curr_state <= DONE;
                        else
                            curr_state <= S4;
                        end if;
                    when S4 =>
                         curr_state <= READ;
                    when READ => 
                         curr_state <= S2;
                    when DONE =>
                        if i_start <= '0' then 
                            curr_state <= IDLE;
                        end if;                              
                    when  others =>
                end case;               
            end if;
        end process;
        
    -- counter_en --> abilita incremento di contatore         counter_sel --> come incrementa
    -- k_en       --> abilita la lettura di k                 k_sel             --> posizione che va memorizza
    -- s_en       --> abilita la lettura di s                      
    -- c_en       --> abilita la lettura di c-iesima coeff
    -- w_en       --> abilita la lettura di input              w_sel            --> tipo di input(0000 o i_mem_data)
    -- add_calc_we -->abilita incremento di indirizzo
        process(curr_state) is
        -- combinatorial
        begin
            o_done <= '0';
            k_en <= '0';
            k_sel <= '0';
            s_en <='0';
            o_mem_we <= '0';
            o_mem_en <= '0';
            counter_en <= '0';
            counter_sel <= "00";
            add_calc_en <= '1';
            add_calc_we <= '0';
            for i in 0 to 6 loop
                c_en(i) <= '0';
            end loop;
            w_en <= '0';
            w_sel <= '0';
            
            case curr_state is
                when IDLE => 
                when END_RESET =>
                     add_calc_en <= '0';  
                when START =>
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    counter_en <= '1';
                    counter_sel <= "01";
                when S0 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    k_en <= '1';
                    k_sel <= '1';                  
                when R_K1 =>
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    k_en <= '1';
                    k_sel <= '0';                               
                when R_K0 =>
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    s_en <= '1';
                when R_S => 
                    counter_en <= '1';
                    if o_s(0) = '1' then
                        counter_sel <= "10";
                    else
                        counter_sel <= "01";
                    end if;
                when SEL_F =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                when S1 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    c_en(0) <= '1';
                when R_C0 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    c_en(1) <= '1';
                when R_C1 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    c_en(2) <= '1'; 
                when R_C2 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    c_en(3) <= '1';                    
                when R_C3 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1';
                    c_en(4) <= '1';
                when R_C4 =>
                    if o_s(0) = '0' then
                        counter_sel <= "10";
                    else 
                        counter_sel <= "01";
                    end if;
                    counter_en <= '1';
                    o_mem_we <= '0';
                    o_mem_en <= '1';  
                    c_en(5) <= '1'; 
                when R_C5 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1'; 
                    c_en(6) <= '1';      
                when R_C6 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1'; 
                    w_en <= '1'; 
                    w_sel <= '1';
                when R_W3 =>
                    counter_en <= '1';
                    counter_sel <= "01";
                    o_mem_we <= '0';
                    o_mem_en <= '1'; 
                    w_en <= '1';
                    w_sel <= '1';
                when R_W4 =>
                    o_mem_we <= '0';
                    o_mem_en <= '1'; 
                    w_en <= '1'; 
                    w_sel <= '1';
                when R_W5 =>
                    w_en <= '1'; 
                    w_sel <= '1';
                when R_W6 =>
                when S2 =>         
                    add_calc_we <= '1';
                    o_mem_we <= '1';
                    o_mem_en <= '1';
                when WRITE =>
                    counter_en <= '1';
                    counter_sel <= "01";
                when S3 =>
                    if o_counter < s_counter_stop then
                        o_mem_we <= '0';
                        o_mem_en <= '1';
                    end if;
                when S4 =>
                    w_en <= '1'; 
                    if o_counter >= s_counter_stop then
                        w_sel <= '0';
                    else
                        w_sel <= '1';
                    end if;
                when READ =>                   
                when DONE =>
                    if i_start = '1' then 
                        o_done <= '1';
                    end if;
                when others =>
            end case;
        end process;
        
        -- filtro
        --Lo scopo di process è quello di calcolare i risultati da fornire all'uscita
        --le operazioni usate sono: operazione Mac, shif e correzione in base al segno e la verifica di saturazione
        --I segnali usati: i_f --> i dati di input, o_c_arr -->coefficiente e 2 variabili temporabili
        process(i_f)
            variable tmp : signed(31 downto 0);  
            variable result : signed(31 downto 0);     
            begin
            
        result :=(others=>'0');
        tmp := (others => '0');
        result := resize(signed(i_f(0)) * signed(o_c_arr(0)), 32)+resize(signed(i_f(1)) * signed(o_c_arr(1)), 32)+
                  resize(signed(i_f(2)) * signed(o_c_arr(2)), 32)+resize(signed(i_f(3)) * signed(o_c_arr(3)), 32)+
                  resize(signed(i_f(4)) * signed(o_c_arr(4)), 32)+resize(signed(i_f(5)) * signed(o_c_arr(5)), 32)+
                  resize(signed(i_f(6)) * signed(o_c_arr(6)), 32);
        tmp := shift_right(result, 6) + shift_right(result, 10);
        if result(31) = '1' then
           tmp := tmp +2;
        end if;
        if o_s(0) = '0' then
            tmp := tmp+ shift_right(result,4);
            tmp := tmp+ shift_right(result,8);
            if result(31) = '1' then
                tmp := tmp +2;
            end if;                  
        end if;
        if tmp > 127 then
            o_f <= std_logic_vector(to_signed(127,8));
        elsif tmp < -128 then
            o_f <= std_logic_vector(to_signed(-128,8));
        else
            o_f <= std_logic_vector(resize(tmp, 8));
        end if;          
        end process;
        
        i_f(0) <= o_w_arr(0);
        i_f(1) <= o_w_arr(1);
        i_f(2) <= o_w_arr(2);
        i_f(3) <= o_w_arr(3);
        i_f(4) <= o_w_arr(4);
        i_f(5) <= o_w_arr(5);
        i_f(6) <= o_w_arr(6);
        
        o_mem_data <= o_f;
               

    end Behavioral;
