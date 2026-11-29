-- DM_tb.vhd : testbench de la memoria de datos (sin reloj; escritura y
-- lectura combinacionales, como en la guia de la clase 9)
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity DM_tb is
end entity DM_tb;

architecture testbench of DM_tb is
    signal Address : std_logic_vector(31 downto 0) := (others => '0');
    signal DataWr  : std_logic_vector(31 downto 0) := (others => '0');
    signal DMWr    : std_logic := '0';
    signal DMCtrl  : std_logic_vector(2 downto 0) := "010";
    signal DataRd  : std_logic_vector(31 downto 0);
    constant T : time := 10 ns;
begin
    UUT : entity work.DM
        port map (Address => Address, DataWr => DataWr,
                  DMWr => DMWr, DMCtrl => DMCtrl, DataRd => DataRd);

    estimulos : process
        -- Escribe (DMWr=1 durante T) y deja DMWr en 0
        procedure escribir (a : std_logic_vector(31 downto 0);
                            d : std_logic_vector(31 downto 0);
                            c : std_logic_vector(2 downto 0)) is
        begin
            Address <= a; DataWr <= d; DMCtrl <= c; DMWr <= '1';
            wait for T;
            DMWr <= '0';
        end procedure;

        -- Lee y compara
        procedure leer (nombre : string;
                        a : std_logic_vector(31 downto 0);
                        c : std_logic_vector(2 downto 0);
                        esp : std_logic_vector(31 downto 0)) is
        begin
            Address <= a; DMCtrl <= c; DMWr <= '0';
            wait for 2 ns;
            assert DataRd = esp report "ERROR " & nombre severity error;
        end procedure;
    begin
        -- 1: SW / LW
        escribir(x"00000000", x"DEADBEEF", "010");
        leer("1a LW dir0", x"00000000", "010", x"DEADBEEF");
        escribir(x"00000004", x"12345678", "010");
        leer("1b LW dir4", x"00000004", "010", x"12345678");
        -- 2: little-endian: cada byte de DEADBEEF
        leer("2a byte0", x"00000000", "100", x"000000EF");
        leer("2b byte1", x"00000001", "100", x"000000BE");
        leer("2c byte2", x"00000002", "100", x"000000AD");
        leer("2d byte3", x"00000003", "100", x"000000DE");
        -- 3: SH / LH / LHU
        escribir(x"00000010", x"0000FF80", "001");
        leer("3a LH negativo",  x"00000010", "001", x"FFFFFF80");
        leer("3b LHU",          x"00000010", "101", x"0000FF80");
        escribir(x"00000014", x"0000007F", "001");
        leer("3c LH positivo",  x"00000014", "001", x"0000007F");
        -- 4: SB / LB / LBU
        escribir(x"00000020", x"00000080", "000");
        leer("4a LB negativo",  x"00000020", "000", x"FFFFFF80");
        leer("4b LBU",          x"00000020", "100", x"00000080");
        escribir(x"00000021", x"0000007F", "000");
        leer("4c LB positivo",  x"00000021", "000", x"0000007F");
        -- 5: SB solo cambia 1 byte
        escribir(x"00000000", x"000000AA", "000");
        leer("5 SB no toca los demas", x"00000000", "010", x"DEADBEAA");
        -- 6: integridad de la direccion 4
        leer("6 integridad dir4", x"00000004", "010", x"12345678");
        -- 7: sobreescritura
        escribir(x"00000040", x"000000AA", "000");
        escribir(x"00000040", x"000000BB", "000");
        leer("7 sobreescritura", x"00000040", "100", x"000000BB");
        -- 8: DMWr=0 no escribe aunque cambien los datos
        DataWr <= x"FFFFFFFF"; Address <= x"00000040"; DMWr <= '0';
        wait for T;
        leer("8 sin DMWr no escribe", x"00000040", "100", x"000000BB");
        -- 9: la escritura es combinacional: se ve sin esperar ningun flanco
        Address <= x"00000060"; DataWr <= x"CAFEBABE"; DMCtrl <= "010"; DMWr <= '1';
        wait for 1 ns;
        assert DataRd = x"CAFEBABE" report "ERROR 9: escritura combinacional" severity error;
        DMWr <= '0'; wait for T;
        leer("9b persiste tras DMWr=0", x"00000060", "010", x"CAFEBABE");
        -- 10: DMCtrl invalido lee 0
        leer("10 DMCtrl invalido", x"00000000", "111", x"00000000");

        report "=== DM: pruebas terminadas ===" severity note;
        wait;
    end process estimulos;
end architecture testbench;
