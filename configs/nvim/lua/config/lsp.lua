vim.api.nvim_create_autocmd("BufWritePre", {
	pattern = { "*.js", "*.jsx", "*.ts", "*.tsx" },
	callback = function()
		if vim.fn.exists(":EslintFixAll") > 0 then
			vim.cmd("EslintFixAll")
		else
			vim.lsp.buf.code_action({
				context = { only = { "source.fixAll.eslint" } },
				apply = true,
			})
		end
	end,
})
