----------------------------------------------------------------------------------
-- Module Name: fault_detection_system - Behavioral
-- Target Device: Artix-7 XC7A35T (EDGE FPGA Development Board)
-- Description: Fully Automated Multi-Sensor Fault Detection
--              - Continuous Real-Time Streaming (No Averaging Delay)
----------------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity fault_detection_system is
    Port (
        clk           : in  STD_LOGIC;                           
        rst           : in  STD_LOGIC;                           
        enter_btn     : in  STD_LOGIC;                           
        sw_dht_trig   : in  STD_LOGIC;                           
        sw_mpu_trig   : in  STD_LOGIC;                           
        data_in       : in  STD_LOGIC_VECTOR(7 downto 0);        
        dht11_data    : inout STD_LOGIC;                         
        mpu_scl       : inout STD_LOGIC;                         
        mpu_sda       : inout STD_LOGIC;                         
        anode         : out STD_LOGIC_VECTOR(3 downto 0);        
        seg           : out STD_LOGIC_VECTOR(6 downto 0);        
        dp            : out STD_LOGIC;                           
        ready_led     : out STD_LOGIC;                           
        uart_tx_out   : out STD_LOGIC                            
    );
end fault_detection_system;

architecture Behavioral of fault_detection_system is

    type main_fsm_type is (
        ST_INIT_SYS,
        ST_SAMP_DHT_LOOP,
        ST_SAMP_MPU_LOOP,
        ST_EVAL_FAULTS
    );
    signal main_state : main_fsm_type := ST_INIT_SYS;

    signal current_val    : unsigned(7 downto 0) := (others => '0');
    signal avg_temp       : unsigned(7 downto 0) := (others => '0');
    signal avg_accel      : unsigned(7 downto 0) := (others => '0');
    
    signal ready_led_reg  : std_logic := '0';

    component uart_streamer is
        generic (
            CLK_FREQ   : integer := 50_000_000;
            BAUD_RATE  : integer := 115200;
            SAMPLE_DIV : integer := 50_000_000
        );
        port (
            clk            : in  std_logic;
            rst_n          : in  std_logic;
            dht11_temp     : in  std_logic_vector(7 downto 0);
            mpu6050_accel  : in  std_logic_vector(7 downto 0);
            manual_current : in  std_logic_vector(7 downto 0);
            tx_data        : out std_logic_vector(7 downto 0);
            tx_start       : out std_logic;
            tx_busy        : in  std_logic
        );
    end component;

    component uart_tx is
        generic (
            CLK_FREQ : integer := 50_000_000;
            BAUD     : integer := 115200
        );
        port (
            clk      : in  std_logic;
            rst_n    : in  std_logic;
            tx_data  : in  std_logic_vector(7 downto 0);
            tx_start : in  std_logic;
            tx       : out std_logic;
            tx_busy  : out std_logic
        );
    end component;

    signal rst_n_sig      : std_logic;
    signal uart_data_sig  : std_logic_vector(7 downto 0);
    signal uart_start_sig : std_logic;
    signal uart_busy_sig  : std_logic;

    type dht_state_type is (
        DHT_IDLE, DHT_START_LOW, DHT_RELEASE, DHT_WAIT_LOW_RESP,
        DHT_WAIT_HIGH_RESP, DHT_WAIT_BIT_START, DHT_READ_BIT_LOW,
        DHT_READ_BIT_HIGH, DHT_CHECK
    );
    signal dht_state     : dht_state_type := DHT_IDLE;
    signal dht_drive_low : std_logic := '0';
    signal dht_clk_cnt   : integer range 0 to 5_000_000 := 0;
    signal bit_cnt       : integer range 0 to 40 := 0;
    signal shift_reg     : std_logic_vector(39 downto 0) := (others => '0');
    signal dht_sync1     : std_logic := '1';
    signal dht_sync2     : std_logic := '1';
    signal dht_busy      : std_logic := '0';
    signal dht_done      : std_logic := '0';
    signal dht_start     : std_logic := '0';
    signal dht_temp_byte : std_logic_vector(7 downto 0) := (others => '0');
    signal cooldown_timer: integer range 0 to 50_000_000 := 0;

    type i2c_state_type is (
        I2C_IDLE, I2C_WAKE_START, I2C_WAKE_DEV, I2C_WAKE_REG, I2C_WAKE_VAL, I2C_WAKE_STOP,
        I2C_READ_START, I2C_READ_DEV_W, I2C_READ_REG, I2C_READ_RESTART, I2C_READ_DEV_R,
        I2C_READ_BYTE, I2C_READ_NACK, I2C_READ_STOP
    );
    signal i2c_state     : i2c_state_type := I2C_IDLE;
    signal scl_drive_low : std_logic := '0';
    signal sda_drive_low : std_logic := '0';
    signal i2c_clk_cnt   : integer range 0 to 500 := 0;
    signal i2c_phase     : integer range 0 to 3 := 0;
    signal i2c_step_tick : std_logic := '0';
    signal i2c_bit_cnt   : integer range 0 to 7 := 7;
    signal i2c_tx_byte   : std_logic_vector(7 downto 0) := (others => '0');
    signal i2c_rx_byte   : std_logic_vector(7 downto 0) := (others => '0');
    signal mpu_busy      : std_logic := '0';
    signal mpu_done      : std_logic := '0';
    signal mpu_start_read: std_logic := '0';
    signal mpu_start_wake: std_logic := '0';

    signal refresh_cnt   : unsigned(19 downto 0) := (others => '0');
    signal active_nibble : std_logic_vector(3 downto 0) := (others => '0');

    function hex_to_seg(nibble : std_logic_vector(3 downto 0)) return std_logic_vector is
    begin
        case nibble is
            when "0000" => return "1000000"; when "0001" => return "1111001";
            when "0010" => return "0100100"; when "0011" => return "0110000";
            when "0100" => return "0011001"; when "0101" => return "0010010";
            when "0110" => return "0000010"; when "0111" => return "1111000";
            when "1000" => return "0000000"; when "1001" => return "0010000";
            when "1010" => return "0001000"; when "1011" => return "0000011";
            when "1100" => return "1000110"; when "1101" => return "0100001";
            when "1110" => return "0000110"; when "1111" => return "0001110";
            when others => return "1111111";
        end case;
    end function;

begin

    rst_n_sig <= not rst;

    inst_uart_streamer : uart_streamer
        generic map ( clk_freq => 50_000_000, baud_rate => 115200, sample_div => 50_000_000 )
        port map (
            clk => clk, rst_n => rst_n_sig, dht11_temp => std_logic_vector(avg_temp),
            mpu6050_accel => std_logic_vector(avg_accel), manual_current => std_logic_vector(current_val),
            tx_data => uart_data_sig, tx_start => uart_start_sig, tx_busy => uart_busy_sig
        );

    inst_uart_tx : uart_tx
        generic map ( clk_freq => 50_000_000, baud => 115200 )
        port map (
            clk => clk, rst_n => rst_n_sig, tx_data => uart_data_sig,
            tx_start => uart_start_sig, tx => uart_tx_out, tx_busy => uart_busy_sig
        );

    dht11_data <= '0' when dht_drive_low = '1' else 'Z';
    mpu_scl    <= '0' when scl_drive_low = '1' else 'Z';
    mpu_sda    <= '0' when sda_drive_low = '1' else 'Z';
    dp         <= '1';
    
    ready_led  <= ready_led_reg;

    process(clk) begin
        if rising_edge(clk) then
            dht_sync1 <= dht11_data; dht_sync2 <= dht_sync1;
        end if;
    end process;

    process(clk, rst) begin
        if rst = '1' then
            i2c_clk_cnt <= 0; i2c_phase <= 0; i2c_step_tick <= '0';
        elsif rising_edge(clk) then
            i2c_step_tick <= '0';
            if i2c_clk_cnt = 124 then
                i2c_clk_cnt <= 0; i2c_step_tick <= '1';
                if i2c_phase = 3 then i2c_phase <= 0; else i2c_phase <= i2c_phase + 1; end if;
            else
                i2c_clk_cnt <= i2c_clk_cnt + 1;
            end if;
        end if;
    end process;

    ------------------------------------------------------------------------------
    -- DHT11 FSM 
    ------------------------------------------------------------------------------
    process(clk, rst)
        variable sum_val : unsigned(11 downto 0);
    begin
        if rst = '1' then
            dht_state <= DHT_IDLE; dht_drive_low <= '0'; dht_clk_cnt <= 0;
            bit_cnt <= 0; dht_busy <= '0'; dht_done <= '0';
            cooldown_timer <= 0; dht_temp_byte <= (others => '0');
        elsif rising_edge(clk) then
            dht_done <= '0';

            if cooldown_timer > 0 then cooldown_timer <= cooldown_timer - 1; end if;

            if (dht_state /= DHT_IDLE and dht_state /= DHT_START_LOW) and (dht_clk_cnt > 2_500_000) then
                dht_state      <= DHT_IDLE;
                dht_drive_low  <= '0';
                dht_busy       <= '0';
                dht_done       <= '1';
                dht_temp_byte  <= x"FF"; 
                cooldown_timer <= 50_000_000;
            else
                case dht_state is
                    when DHT_IDLE =>
                        dht_drive_low <= '0'; dht_busy <= '0';
                        if (dht_start = '1') and (cooldown_timer = 0) then
                            dht_busy <= '1'; dht_state <= DHT_START_LOW; dht_clk_cnt <= 0;
                        end if;

                    when DHT_START_LOW =>
                        dht_drive_low <= '1';
                        if dht_clk_cnt < 900_000 then dht_clk_cnt <= dht_clk_cnt + 1;
                        else dht_clk_cnt <= 0; dht_drive_low <= '0'; dht_state <= DHT_RELEASE; end if;

                    when DHT_RELEASE =>
                        if dht_sync2 = '1' then dht_clk_cnt <= 0; dht_state <= DHT_WAIT_LOW_RESP;
                        else dht_clk_cnt <= dht_clk_cnt + 1; end if;

                    when DHT_WAIT_LOW_RESP =>
                        if dht_sync2 = '0' then dht_clk_cnt <= 0; dht_state <= DHT_WAIT_HIGH_RESP;
                        else dht_clk_cnt <= dht_clk_cnt + 1; end if;

                    when DHT_WAIT_HIGH_RESP =>
                        if dht_sync2 = '1' then dht_clk_cnt <= 0; dht_state <= DHT_WAIT_BIT_START;
                        else dht_clk_cnt <= dht_clk_cnt + 1; end if;

                    when DHT_WAIT_BIT_START =>
                        if dht_sync2 = '0' then dht_clk_cnt <= 0; bit_cnt <= 39; dht_state <= DHT_READ_BIT_LOW;
                        else dht_clk_cnt <= dht_clk_cnt + 1; end if;

                    when DHT_READ_BIT_LOW =>
                        if dht_sync2 = '1' then dht_clk_cnt <= 0; dht_state <= DHT_READ_BIT_HIGH;
                        else dht_clk_cnt <= dht_clk_cnt + 1; end if;

                    when DHT_READ_BIT_HIGH =>
                        if dht_sync2 = '0' then
                            if dht_clk_cnt > 2_000 then shift_reg(bit_cnt) <= '1'; else shift_reg(bit_cnt) <= '0'; end if;
                            if bit_cnt = 0 then dht_state <= DHT_CHECK;
                            else bit_cnt <= bit_cnt - 1; dht_clk_cnt <= 0; dht_state <= DHT_READ_BIT_LOW; end if;
                        else dht_clk_cnt <= dht_clk_cnt + 1; end if;

                    when DHT_CHECK =>
                        sum_val := unsigned("0000" & shift_reg(39 downto 32)) + unsigned("0000" & shift_reg(31 downto 24)) +
                                   unsigned("0000" & shift_reg(23 downto 16)) + unsigned("0000" & shift_reg(15 downto 8));
                        if std_logic_vector(sum_val(7 downto 0)) = shift_reg(7 downto 0) then
                            dht_temp_byte <= shift_reg(23 downto 16);
                        end if;
                        cooldown_timer <= 50_000_000;
                        dht_done <= '1'; dht_busy <= '0'; dht_state <= DHT_IDLE;
                end case;
            end if;
        end if;
    end process;

    ------------------------------------------------------------------------------
    -- MPU6050 I2C Controller
    ------------------------------------------------------------------------------
    process(clk, rst)
    begin
        if rst = '1' then
            i2c_state <= I2C_IDLE; scl_drive_low <= '0'; sda_drive_low <= '0';
            mpu_busy <= '0'; mpu_done <= '0'; i2c_rx_byte <= (others => '0');
        elsif rising_edge(clk) then
            mpu_done <= '0';
            if i2c_step_tick = '1' then
                case i2c_state is
                    when I2C_IDLE =>
                        scl_drive_low <= '0'; sda_drive_low <= '0'; mpu_busy <= '0';
                        if mpu_start_wake = '1' then mpu_busy <= '1'; i2c_state <= I2C_WAKE_START;
                        elsif mpu_start_read = '1' then mpu_busy <= '1'; i2c_state <= I2C_READ_START; end if;

                    when I2C_WAKE_START =>
                        if i2c_phase = 1 then sda_drive_low <= '1'; end if;
                        if i2c_phase = 3 then scl_drive_low <= '1'; i2c_tx_byte <= "11010000"; i2c_bit_cnt <= 7; i2c_state <= I2C_WAKE_DEV; end if;

                    when I2C_WAKE_DEV =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= not i2c_tx_byte(i2c_bit_cnt); end if;
                        if i2c_phase = 2 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 3 then
                            if i2c_bit_cnt = 0 then i2c_tx_byte <= "01101011"; i2c_bit_cnt <= 7; i2c_state <= I2C_WAKE_REG; else i2c_bit_cnt <= i2c_bit_cnt - 1; end if;
                        end if;

                    when I2C_WAKE_REG =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= not i2c_tx_byte(i2c_bit_cnt); end if;
                        if i2c_phase = 2 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 3 then
                            if i2c_bit_cnt = 0 then i2c_tx_byte <= "00000000"; i2c_bit_cnt <= 7; i2c_state <= I2C_WAKE_VAL; else i2c_bit_cnt <= i2c_bit_cnt - 1; end if;
                        end if;

                    when I2C_WAKE_VAL =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= not i2c_tx_byte(i2c_bit_cnt); end if;
                        if i2c_phase = 2 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 3 then
                            if i2c_bit_cnt = 0 then i2c_state <= I2C_WAKE_STOP; else i2c_bit_cnt <= i2c_bit_cnt - 1; end if;
                        end if;

                    when I2C_WAKE_STOP =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= '1'; end if;
                        if i2c_phase = 1 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 2 then sda_drive_low <= '0'; end if;
                        if i2c_phase = 3 then mpu_done <= '1'; mpu_busy <= '0'; i2c_state <= I2C_IDLE; end if;

                    when I2C_READ_START =>
                        if i2c_phase = 1 then sda_drive_low <= '1'; end if;
                        if i2c_phase = 3 then scl_drive_low <= '1'; i2c_tx_byte <= "11010000"; i2c_bit_cnt <= 7; i2c_state <= I2C_READ_DEV_W; end if;

                    when I2C_READ_DEV_W =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= not i2c_tx_byte(i2c_bit_cnt); end if;
                        if i2c_phase = 2 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 3 then
                            if i2c_bit_cnt = 0 then i2c_tx_byte <= "00111011"; i2c_bit_cnt <= 7; i2c_state <= I2C_READ_REG; else i2c_bit_cnt <= i2c_bit_cnt - 1; end if;
                        end if;

                    when I2C_READ_REG =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= not i2c_tx_byte(i2c_bit_cnt); end if;
                        if i2c_phase = 2 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 3 then
                            if i2c_bit_cnt = 0 then i2c_state <= I2C_READ_RESTART; else i2c_bit_cnt <= i2c_bit_cnt - 1; end if;
                        end if;

                    when I2C_READ_RESTART =>
                        if i2c_phase = 0 then scl_drive_low <= '0'; sda_drive_low <= '0'; end if;
                        if i2c_phase = 1 then sda_drive_low <= '1'; end if;
                        if i2c_phase = 3 then scl_drive_low <= '1'; i2c_tx_byte <= "11010001"; i2c_bit_cnt <= 7; i2c_state <= I2C_READ_DEV_R; end if;

                    when I2C_READ_DEV_R =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= not i2c_tx_byte(i2c_bit_cnt); end if;
                        if i2c_phase = 2 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 3 then
                            if i2c_bit_cnt = 0 then i2c_bit_cnt <= 7; i2c_state <= I2C_READ_BYTE; else i2c_bit_cnt <= i2c_bit_cnt - 1; end if;
                        end if;

                    when I2C_READ_BYTE =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= '0'; end if;
                        if i2c_phase = 2 then scl_drive_low <= '0'; i2c_rx_byte(i2c_bit_cnt) <= mpu_sda; end if;
                        if i2c_phase = 3 then
                            if i2c_bit_cnt = 0 then i2c_state <= I2C_READ_NACK; else i2c_bit_cnt <= i2c_bit_cnt - 1; end if;
                        end if;

                    when I2C_READ_NACK =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= '0'; end if;
                        if i2c_phase = 2 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 3 then i2c_state <= I2C_READ_STOP; end if;

                    when I2C_READ_STOP =>
                        if i2c_phase = 0 then scl_drive_low <= '1'; sda_drive_low <= '1'; end if;
                        if i2c_phase = 1 then scl_drive_low <= '0'; end if;
                        if i2c_phase = 2 then sda_drive_low <= '0'; end if;
                        if i2c_phase = 3 then mpu_done <= '1'; mpu_busy <= '0'; i2c_state <= I2C_IDLE; end if;

                    when others => i2c_state <= I2C_IDLE;
                end case;
            end if;
        end if;
    end process;

    ------------------------------------------------------------------------------
    -- Master Control FSM (Continuous Real-Time Streaming)
    ------------------------------------------------------------------------------
    process(clk, rst)
    begin
        if rst = '1' then
            main_state     <= ST_INIT_SYS;
            dht_start      <= '0';
            mpu_start_read <= '0';
            mpu_start_wake <= '0';
            ready_led_reg  <= '0';
            current_val    <= (others => '0');
            avg_temp       <= (others => '0');
            avg_accel      <= (others => '0');
        elsif rising_edge(clk) then
            dht_start <= '0'; 

            case main_state is
                when ST_INIT_SYS =>
                    if mpu_busy = '0' then
                        mpu_start_wake <= '1';
                    else
                        mpu_start_wake <= '0';
                        main_state     <= ST_SAMP_DHT_LOOP;
                    end if;

                when ST_SAMP_DHT_LOOP =>
                    current_val <= unsigned(data_in); 
                    
                    -- Grab a single continuous reading
                    if dht_done = '1' then
                        avg_temp   <= unsigned(dht_temp_byte);
                        main_state <= ST_SAMP_MPU_LOOP;
                    elsif (dht_busy = '0') then
                        dht_start <= '1';
                    end if;

                when ST_SAMP_MPU_LOOP =>
                    -- Grab a single continuous reading
                    if mpu_done = '1' then
                        avg_accel      <= unsigned(i2c_rx_byte);
                        mpu_start_read <= '0';
                        main_state     <= ST_EVAL_FAULTS;
                    elsif mpu_busy = '0' then
                        mpu_start_read <= '1';
                    else
                        mpu_start_read <= '0';
                    end if;

                when ST_EVAL_FAULTS =>
                    ready_led_reg <= not ready_led_reg; 
                    
                    -- Instantly loop back for the next real-time read
                    main_state    <= ST_SAMP_DHT_LOOP;

                when others =>
                    main_state <= ST_INIT_SYS;
            end case;
        end if;
    end process;

    ------------------------------------------------------------------------------
    -- 4-Digit 7-Segment Display
    ------------------------------------------------------------------------------
    process(clk, rst)
    begin
        if rst = '1' then refresh_cnt <= (others => '0');
        elsif rising_edge(clk) then refresh_cnt <= refresh_cnt + 1; end if;
    end process;

    process(refresh_cnt, avg_temp, avg_accel)
    begin
        case refresh_cnt(19 downto 18) is
            when "00" => anode <= "0111"; active_nibble <= std_logic_vector(avg_temp(7 downto 4));
            when "01" => anode <= "1011"; active_nibble <= std_logic_vector(avg_temp(3 downto 0));
            when "10" => anode <= "1101"; active_nibble <= std_logic_vector(avg_accel(7 downto 4));
            when "11" => anode <= "1110"; active_nibble <= std_logic_vector(avg_accel(3 downto 0));
            when others => anode <= "1111"; active_nibble <= "0000";
        end case;
    end process;

    seg <= hex_to_seg(active_nibble);

end Behavioral;