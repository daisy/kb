
const chat = (function() {
	
	async function initialize() {
		
		const chat_container = document.getElementById('chat');
		const chat_interface = await waitForElement('div.bpChatContainer');
		
		/* move the chat interface to the container */
		chat_container.appendChild(chat_interface);
		
		const chat_root = await waitForElement('#fab-root');
		const chat_head = await waitForShadowElement('#fab-root', 'div.bpHeaderContentInfo');
		const chat_view = await waitForShadowElement('#fab-root', 'div.bpMessageListViewport');
		const chat_box = chat_root.shadowRoot.querySelector('textarea.bpComposerInput');
		const chat_close = chat_root.shadowRoot.querySelector('div.bpHeaderContentActionsContainer > svg');
		const chat_emojis = chat_root.shadowRoot.querySelector('div.bpComposerEmojiPickerContainer');
		
		const chat_btn = document.getElementById('bp-toggle-chat');
		const chat_img = document.getElementById('chat-img');
		
		chat_btn.addEventListener("click", () => {
			setTimeout(() => {
				chat.setChatButton();
			}, 0);
		});
		
		chat_close.addEventListener("click", () => {
			chat.setChatButton();
		});
		
		const skip_link = document.createElement('a');
			skip_link.href = '#bp-toggle-chat';
			skip_link.innerHTML = 'Ask a question';
			skip_link.classList.add('chat-skip');
			
		skip_link.addEventListener('click', function(event) {
			event.preventDefault();
			chat_box.focus();
		});
		
		chat_head.appendChild(skip_link);
		
		chat_emojis.setAttribute('hidden','');
		
		const style = document.createElement('style');
			style.id = 'custom-bp-styles';
			style.textContent = `
/* show the message scrollbar */
.bpMessageListContainer {
	scrollbar-width: thin !important;
	scrollbar-color: #888888 #f1f1f1 !important;
}

/* visually hide the jump to question link */
a.chat-skip {
	clip-path: inset(100%);
	clip: rect(1px, 1px, 1px, 1px);
	height: 1px;
	overflow: hidden;
	position: absolute;
	white-space: nowrap;
	width: 1px;
}

/* hide app questions */
div.bpHitlCsat,
div.bpMessageContainer[data-direction='system'] {
	display: none;
}
`;
	
		chat_root.shadowRoot.appendChild(style);
		
		/* aria tag all q/a in the chat viewport */
		
		if (chat_view) {
		
			const messages = chat_view.querySelectorAll('div.bpMessageContainer');
			
			for (let i = 0; i < messages.length; i++) {
				addChatMessageARIA(messages[i]);
			} 
		}
	
		
		/* watch for new writes to the chat viewport */
		
		const observer = new MutationObserver((mutationsList) => {
			
			for (let mutation of mutationsList) {
				
				if (mutation.type === 'childList') {
				
					mutation.addedNodes.forEach((node) => {
						
						if (node.nodeType === Node.ELEMENT_NODE) {
						
							addChatMessageARIA(node);
							
							if (node.dataset.direction && (node.dataset.direction === 'incoming')) {
								/* set response to current */
								const ex_current = chat_view.querySelector('div[aria-current]');
								
								if (ex_current) {
									ex_current.removeAttribute('aria-current');
								}
								
								node.setAttribute('aria-current', 'true');
								
								/* give focus */
								node.focus();
							}
						}
					});
				}
			}
		});
		
		observer.observe(chat_view, { childList: true, subtree: true });
	}

	
	/* improves the accessibility of the open/close chat dialog buttons */
	
	let chat_open = false;
	
	function setChatButton() {
	
		const chat_btn = document.getElementById('bp-toggle-chat');
		const chat_img = document.getElementById('chat-img');
		const chat_box = document.getElementById('fab-root').shadowRoot.querySelector('textarea.bpComposerInput');
		
		chat_open = !chat_open;
		
		chat_btn.setAttribute('aria-expanded', chat_open);
		chat_img.setAttribute('alt', (chat_open ? 'Close chat' : 'Open chat'));
		
		if (chat_open) {
			chat_box.focus();
		}
		
		else {
			chat_btn.focus();
		}
	}
	
		
	/* add aria attributes to enhance message accessibility */
	function addChatMessageARIA(elem) {
		if (elem.dataset.direction) {
			if (elem.dataset.direction === 'outgoing' || elem.dataset.direction === 'incoming') {
				elem.setAttribute('role', 'region');
				elem.setAttribute('aria-label', (elem.dataset.direction === 'incoming' ? 'Chat response' : 'Chat question'));
				elem.setAttribute('tabindex', '0');
			}
		}
	}
	
	
	/* purely for testing */
	function addTestMessage(msg, dir) {
		/* 
		 * directions are:
		 * - outgoing - chat question
		 * - incoming - chat response
		 * - system - botpress message
		 */
		
		const chat_view = document.getElementById('fab-root').shadowRoot.querySelector('div.bpMessageListViewport');
		
		const new_chat = document.createElement('div');
			new_chat.setAttribute('data-direction', dir);
			new_chat.appendChild(document.createTextNode(msg));
		
		chat_view.appendChild(new_chat)
	}

	
	/* waitFor functions pause execution until the chat and shadow dom are loaded */
	
	function waitForElement(selector) {
	
		return new Promise((resolve) => {
			
			const existingElement = document.querySelector(selector);
				
				if (existingElement) {
					return resolve(existingElement);
				}
				
				const observer = new MutationObserver(() => {
				
				const element = document.querySelector(selector);
				
				if (element) {
					observer.disconnect(); // Stop watching once found
					resolve(element);
				}
			});
	
			observer.observe(document.body, {
				childList: true,
				subtree: true
			});
		});
	}
	
	
	async function waitForShadowElement(hostSelector, innerSelector, timeout = 5000) {
	
		const host = await waitForElementInShadow(document, hostSelector, timeout);
	
		if (host.tagName.includes('-')) {
			await customElements.whenDefined(host.tagName.toLowerCase());
		}
		
		while (!host.shadowRoot) {
			await new Promise(resolve => requestAnimationFrame(resolve));
		}
		
		return waitForElementInShadow(host.shadowRoot, innerSelector, timeout);
	}
	
	
	
	function waitForElementInShadow(root, selector, timeout) {
		
		return new Promise((resolve, reject) => {
			
			const existing = root.querySelector(selector);
			
			if (existing) return resolve(existing);
			
			const observer = new MutationObserver(() => {
				
				const target = root.querySelector(selector);
				
				if (target) {
					observer.disconnect();
					clearTimeout(timer);
					resolve(target);
				}
			});
			
			observer.observe(root, { childList: true, subtree: true });
			
			const timer = setTimeout(() => {
				observer.disconnect();
			}, timeout);
		});
	}
	
	return {
		initialize() {
			initialize();
		},
		
		setChatButton() {
			setChatButton();
		},
		
		test(msg, dir) {
			addTestMessage(msg,dir);
		}
	}

})();


chat.initialize();

