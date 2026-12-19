/***********************************************************************************
 * Copyright (C) 2023 National Research University of Electronic Technology (MIET),
 * Institute of Microdevices and Control Systems.
 * See LICENSE file for licensing details.
 *
 * This file is a part of miriscv core.
 *
 ***********************************************************************************/

module miriscv_write_back_stage
  import miriscv_pkg::XLEN;
  import miriscv_pkg::ILEN;
  import miriscv_gpr_pkg::GPR_ADDR_W;
  import miriscv_decode_pkg::LSU_DATA;
  import miriscv_decode_pkg::ALU_DATA;
  import miriscv_decode_pkg::MDU_DATA;
  import miriscv_lsu_pkg::MEM_ACCESS_W;
  import miriscv_decode_pkg::WB_SRC_W;
#(
  parameter bit RVFI = 1'b0
) (
  // Clock, reset
  input  logic                    clk_i,
  input  logic                    arstn_i,

  input  logic                    cu_kill_w_i,
  input  logic                    cu_stall_w_i,
  output logic                    w_stall_req_o,

  input  logic                    m_valid_i,

  input  logic [XLEN-1:0]         m_alu_result_i,
  input  logic [XLEN-1:0]         m_mdu_result_i,

  input  logic                    m_mem_req_i,
  input  logic [MEM_ACCESS_W-1:0] m_mem_size_i,
  input  logic [1:0]              m_mem_addr_lu_i,

  input  logic                    m_gpr_wr_en_i,
  input  logic [GPR_ADDR_W-1:0]   m_gpr_wr_addr_i,
  input  logic [WB_SRC_W-1:0]     m_gpr_src_sel_i,

  input  logic                    m_branch_i,
  input  logic                    m_jal_i,
  input  logic                    m_jalr_i,
  input  logic [XLEN-1:0]         m_target_pc_i,
  input  logic [XLEN-1:0]         m_next_pc_i,
  input  logic                    m_prediction_i,
  input  logic                    m_br_j_taken_i,

  output logic                    w_valid_o,
  output logic                    w_gpr_wr_en_o,
  output logic [GPR_ADDR_W-1:0]   w_gpr_wr_addr_o,
  output logic [XLEN-1:0]         w_gpr_wr_data_o,

  output logic                    w_branch_o,
  output logic                    w_jal_o,
  output logic                    w_jalr_o,
  output logic [XLEN-1:0]         w_target_pc_o,
  output logic [XLEN-1:0]         w_next_pc_o,
  output logic                    w_prediction_o,
  output logic                    w_br_j_taken_o,

  // Data memory interface
  input  logic                    data_rvalid_i,
  input  logic [XLEN-1:0]         data_rdata_i,

  // RVFI
  input  logic                    m_rvfi_wb_we_i,
  input  logic [GPR_ADDR_W-1:0]   m_rvfi_wb_rd_addr_i,
  input  logic [ILEN-1:0]         m_rvfi_instr_i,
  input  logic [GPR_ADDR_W-1:0]   m_rvfi_rs1_addr_i,
  input  logic [GPR_ADDR_W-1:0]   m_rvfi_rs2_addr_i,
  input  logic                    m_rvfi_op1_gpr_i,
  input  logic                    m_rvfi_op2_gpr_i,
  input  logic [XLEN-1:0]         m_rvfi_rs1_rdata_i,
  input  logic [XLEN-1:0]         m_rvfi_rs2_rdata_i,
  input  logic [XLEN-1:0]         m_rvfi_current_pc_i,
  input  logic [XLEN-1:0]         m_rvfi_next_pc_i,
  input  logic                    m_rvfi_valid_i,
  input  logic                    m_rvfi_trap_i,
  input  logic                    m_rvfi_intr_i,
  input  logic                    m_rvfi_mem_req_i,
  input  logic                    m_rvfi_mem_we_i,
  input  logic [MEM_ACCESS_W-1:0] m_rvfi_mem_size_i,
  input  logic [XLEN-1:0]         m_rvfi_mem_addr_i,
  input  logic [XLEN-1:0]         m_rvfi_mem_wdata_i,

  output logic [XLEN-1:0]         w_rvfi_wb_data_o,
  output logic                    w_rvfi_wb_we_o,
  output logic [GPR_ADDR_W-1:0]   w_rvfi_wb_rd_addr_o,
  output logic [ILEN-1:0]         w_rvfi_instr_o,
  output logic [GPR_ADDR_W-1:0]   w_rvfi_rs1_addr_o,
  output logic [GPR_ADDR_W-1:0]   w_rvfi_rs2_addr_o,
  output logic                    w_rvfi_op1_gpr_o,
  output logic                    w_rvfi_op2_gpr_o,
  output logic [XLEN-1:0]         w_rvfi_rs1_rdata_o,
  output logic [XLEN-1:0]         w_rvfi_rs2_rdata_o,
  output logic [XLEN-1:0]         w_rvfi_current_pc_o,
  output logic [XLEN-1:0]         w_rvfi_next_pc_o,
  output logic                    w_rvfi_valid_o,
  output logic                    w_rvfi_trap_o,
  output logic                    w_rvfi_intr_o,
  output logic                    w_rvfi_mem_req_o,
  output logic                    w_rvfi_mem_we_o,
  output logic [MEM_ACCESS_W-1:0] w_rvfi_mem_size_o,
  output logic [XLEN-1:0]         w_rvfi_mem_addr_o,
  output logic [XLEN-1:0]         w_rvfi_mem_wdata_o,
  output logic [XLEN-1:0]         w_rvfi_mem_rdata_o

);


  ////////////////////////
  // Local declarations //
  ////////////////////////

  logic            mem_req;
  logic [XLEN-1:0] w_result;
  logic [XLEN-1:0] load_data;


  /////////////////////
  // Load-Store Unit //
  /////////////////////

  assign mem_req = m_valid_i & m_mem_req_i;

  miriscv_load_mem_unit  
  i_lu 
  (
    .clk_i         ( clk_i           ),
    .arstn_i       ( arstn_i         ),

    .data_rvalid_i ( data_rvalid_i   ),
    .data_rdata_i  ( data_rdata_i    ),

    .lsu_req_i     ( mem_req         ),
    .lsu_kill_i    ( cu_kill_w_i     ),
    .lsu_size_i    ( m_mem_size_i    ),
    .lu_addr_i     ( m_mem_addr_lu_i ),
    .lsu_data_o    ( load_data       ),

    .lsu_stall_o   ( w_stall_req_o   )
  );

  ////////////////////////
  // Writeback data MUX //
  ////////////////////////

  always_comb begin
    unique case (m_gpr_src_sel_i)
      LSU_DATA : w_result = load_data;
      ALU_DATA : w_result = m_alu_result_i;
      MDU_DATA : w_result = m_mdu_result_i;
      default  : w_result = m_alu_result_i;
    endcase
  end

  assign w_valid_o       = m_valid_i;
  assign w_gpr_wr_en_o   = m_gpr_wr_en_i & m_valid_i & ~cu_stall_w_i;
  assign w_gpr_wr_addr_o = m_gpr_wr_addr_i;
  assign w_gpr_wr_data_o = w_result;

  assign w_branch_o      = m_branch_i;
  assign w_jal_o         = m_jal_i;
  assign w_jalr_o        = m_jalr_i;
  assign w_target_pc_o   = m_target_pc_i;
  assign w_next_pc_o     = m_next_pc_i;
  assign w_prediction_o  = m_prediction_i;
  assign w_br_j_taken_o  = m_br_j_taken_i;

  ////////////////////
  // RVFI interface //
  ////////////////////

  assign w_rvfi_wb_data_o        = w_result;
  assign w_rvfi_wb_we_o          = w_gpr_wr_en_o;
  assign w_rvfi_wb_rd_addr_o     = m_rvfi_wb_rd_addr_i;
  assign w_rvfi_instr_o          = m_rvfi_instr_i;
  assign w_rvfi_rs1_addr_o       = m_rvfi_rs1_addr_i;
  assign w_rvfi_rs2_addr_o       = m_rvfi_rs2_addr_i;
  assign w_rvfi_op1_gpr_o        = m_rvfi_op1_gpr_i;
  assign w_rvfi_op2_gpr_o        = m_rvfi_op2_gpr_i;
  assign w_rvfi_rs1_rdata_o      = m_rvfi_rs1_rdata_i;
  assign w_rvfi_rs2_rdata_o      = m_rvfi_rs2_rdata_i;
  assign w_rvfi_current_pc_o     = m_rvfi_current_pc_i;
  assign w_rvfi_next_pc_o        = m_br_j_taken_i ? m_target_pc_i : m_rvfi_next_pc_i;
  assign w_rvfi_valid_o          = m_rvfi_valid_i & ~cu_stall_w_i;
  assign w_rvfi_trap_o           = m_rvfi_trap_i;
  assign w_rvfi_intr_o           = m_rvfi_intr_i;
  assign w_rvfi_mem_req_o        = m_rvfi_mem_req_i;
  assign w_rvfi_mem_we_o         = m_rvfi_mem_we_i;
  assign w_rvfi_mem_size_o       = m_rvfi_mem_size_i;
  assign w_rvfi_mem_addr_o       = m_rvfi_mem_addr_i;
  assign w_rvfi_mem_wdata_o      = m_rvfi_mem_wdata_i;
  assign w_rvfi_mem_rdata_o      = load_data;


endmodule
